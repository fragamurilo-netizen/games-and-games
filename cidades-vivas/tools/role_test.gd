extends Node
## --tool=role_test exercita um piquenique em família e os convites reais da agenda.
const Outings := preload("res://scripts/life/outings.gd")
const Consequences := preload("res://scripts/life/consequences.gd")

class Meadow extends WorldData:
	func height(_x: float, _z: float) -> float:
		return 0.0


class District extends RegionSim:
	func _nearest_area(_p: Vector3, _tipo: String, _max_d: float) -> Dictionary:
		return {"pos": Vector3.ZERO, "area": {"x": 0, "z": 0, "w": 20, "d": 24, "rot": 0}}


class NoticePanel:
	var waypoint := Vector3.INF
	var log := []
	func set_waypoint(pos: Vector3) -> void:
		waypoint = pos
	func toast(msg: String, _kind: String) -> void:
		log.append(msg)
	func notify(_who: String, msg: String) -> void:
		log.append(msg)


var sim := SimWorld.new()
var region := District.new()
var life := LifeSystem.new()
var player := Player.new()
var npcs := NpcManager.new()
var phone := NoticePanel.new()
var hud := phone
var consequences := Consequences.new()
var outings := Outings.new()
var checks := 0
var failures := 0


func _ready() -> void:
	for n: Node in [sim, region, life, npcs, player, consequences, outings]:
		n.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(n)
	player.game = self
	player.collision_layer = 2
	life.setup(self)
	consequences.setup(self)
	region.data = Meadow.new()
	region.routine = Routine.new()
	region.routine.setup(region)
	region.routine.cfg.saidas = []
	region.routine.cfg.familia.piquenique.chance = 1.0
	region.place_life = PlaceLife.new()
	region.place_life.setup(region, region.routine.cfg)
	region.life = null
	outings.setup(self)
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(msg)


func _resident(age: int) -> Person:
	var p := Person.new()
	p.first = "Morador"
	p.id = RegionSim.ID0 + region.people.size()
	p.age = age
	p.needs = {"fome": 0.35, "social": 0.35}
	p.set_meta("porta", Vector3.RIGHT * 45)
	p.set_meta("regiao", true)
	region.by_id[p.id] = p
	region.people.append(p)
	var body := NpcBody.new()
	body.person = p
	body.process_mode = Node.PROCESS_MODE_DISABLED
	body.collision_layer = 2
	add_child(body)
	npcs.bodies[p.id] = body
	return p


func _post(p: Person, when: float, kind := "praca") -> void:
	Clock.minutes = when
	var place := {"dentro": false, "nome": kind, "faz": kind, "pos": p.pos}
	var row := [Clock.day(), [[Clock.minute_of_day(), place], [Clock.minute_of_day() + 65.0, {}]]]
	p.set_meta("plano", row)
	region.place_life.arrive(p, place, when + 65.0)


func _run() -> void:
	var weather := Weather.current
	var rain := Weather.new()
	Weather.current = rain
	rain.rain = 0
	var p := _resident(42)
	var kid := _resident(9)
	for q: Person in [p, kid]:
		q.set_meta("familia", [p.id, kid.id])
	var day := 6
	Clock.minutes = day * 1440.0 + 510.0
	var a := region.routine.plan(p, day)
	var b := region.routine.plan(kid, day)
	_check(a.size() == 3 and b.size() == 3, "Saída conjunta no domingo")
	if a.size() < 3 or b.size() < 3:
		get_tree().quit(1)
		return
	_check(a[1][1].faz == "piquenique" and a[1][0] == b[1][0] and a[1][1].passo == b[1][1].passo, "A família sai junta")
	_check(a[1][1].centro == region.routine._build(p, day + 7)[1][1].centro, "Hábito em outra semana")
	_check(region.routine._build(p, day + 1).size() == 1, "Sem piquenique na segunda")
	var text := outings.text_for()
	_check(text.contains("Piquenique") or text.contains("Domingo"), "Publicação no aplicativo")
	_check(outings.options().size() == 1, "Criança não convida")
	p.set_meta("encontro_match", true)
	p.set_meta("encontro_ate", Clock.minutes + 20.0)
	_check(not outings._willing(p), "Respeitar encontro confirmado no Match")
	p.set_meta("encontro_ate", Clock.minutes - 1.0)
	_check(outings._willing(p), "Voltar a receber convites depois do Match")
	var id := String(outings.options()[0][0])
	outings.perform(id)
	_check(hud.waypoint.is_equal_approx(a[1][1].centro), "Destino pelo GPS")
	_check(outings.prompt().is_empty(), "Sem conversa antes de chegar")
	var snap: Dictionary = JSON.parse_string(JSON.stringify(outings.snapshot()))
	outings.restore(snap)
	_check(not outings.meeting.is_empty() and outings.options().size() == 2, "Recuperar convite")
	_check(outings.perform("sair") == outings.cfg.avisos.cancelado and consequences.contacts.is_empty(), "Desmarcar com antecedência")
	outings.restore(snap)
	Clock.minutes = day * 1440.0 + a[1][0] + 10.0
	region._settle_now(p)
	_check(p.needs.fome == 0.35, "Esperar a família")
	region._settle_now(kid)
	var food := float(p.needs.fome)
	_check(food > 0.35 and kid.needs.fome == food and kid.needs.social > 0.35, "Lanche em família")
	region._settle_now(p)
	_check(p.needs.fome == food, "Só uma porção")
	player.global_position = p.pos + Vector3.RIGHT
	outings._tick()
	_check(outings.prompt().begins_with("E "), "Ação perto de quem convidou")
	npcs.bodies[p.id].hidden_by_cut = true
	_check(outings.prompt().is_empty(), "Sem interação através de parede")
	npcs.bodies[p.id].hidden_by_cut = false
	outings.join()
	Clock.minutes += 10.0
	outings._tick()
	_check(not outings.meeting.is_empty(), "Salto de horário não completa o encontro")
	player.global_position += Vector3.RIGHT * 20
	Clock.minutes += 1
	outings._tick()
	_check(not outings._together, "Afastamento interrompe")
	player.global_position = p.pos + Vector3.RIGHT
	outings.join()
	hud.waypoint = Vector3.ONE * 50
	for i in 6:
		Clock.minutes += 1
		outings._tick()
	_check(outings.meeting.is_empty() and p.relation_to(Mind.PLAYER) == "conhecido", "Chegou e fez contato")
	_check(hud.waypoint == Vector3.ONE * 50, "Preservar destino alterado")
	_check(not p.memory.is_empty() and not consequences.contacts[p.id].lembrancas.is_empty(), "Lembrança persistente")
	_check(p.needs.social > kid.needs.social, "Conversa fortalece o laço")
	outings.text_for()
	_check(outings.options().is_empty(), "Sem repetir a recompensa")
	var r: Dictionary = consequences.contacts[p.id]
	var affection := float(r.afeto)
	_post(p, Clock.minutes + 270.0)
	outings.text_for()
	outings.perform(outings.options()[0][0])
	outings._tick()
	Clock.minutes += 80
	outings._tick()
	_check(r.afeto < affection and outings.meeting.is_empty(), "Faltar depois de confirmar")
	affection = float(r.afeto)
	_post(p, Clock.minutes + 1440.0)
	outings.text_for()
	outings.perform(outings.options()[0][0])
	rain.rain = 0.95
	outings._tick()
	_check(outings.meeting.is_empty() and r.afeto == affection, "Temporal desmarca sem culpa")
	rain.rain = 0.0
	_post(p, Clock.minutes + 1440.0)
	outings.text_for()
	outings.perform(outings.options()[0][0])
	p.state = Person.AWAY
	Clock.minutes += 80.0
	outings._tick()
	_check(outings.meeting.is_empty() and r.afeto == affection, "Anfitrião ausente não pune jogador")
	_post(p, Clock.minutes + 1440.0)
	r.luto = Clock.day() + 2
	outings.text_for()
	_check(outings.options().is_empty(), "Respeitar o luto")
	r.luto = -1
	p.state = Person.DEAD
	outings.text_for()
	_check(outings.options().is_empty(), "Morte impede encontro")
	Weather.current = weather
	rain.free()
	print("Rolê · %d verificações · %d falhas" % [checks, failures])
	get_tree().quit(1 if failures else 0)
