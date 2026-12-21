extends Node
## --tool=consequencias_test valida os efeitos na simulação e a reabertura do save.
const Consequences := preload("res://scripts/life/consequences.gd")

class Dispatch:
	extends RefCounted
	var reports := 0
	var crimes := 0
	var messages := []
	var waypoint := Vector3.INF
	func reported(_pos: Vector3) -> void:
		reports += 1
	func commit(kind: String, _pos: Vector3) -> void:
		if kind == "invasao":
			crimes += 1
	func set_waypoint(pos: Vector3) -> void:
		waypoint = pos
	func toast(text: String, _kind: String) -> void:
		messages.append(text)
	func notify(_name: String, text: String) -> void:
		messages.append(text)


class SmallNav:
	extends Nav
	func path(_a: Vector3, _bid: int, _fi: int, b: Vector3, _tb: int, _tf: int) -> PackedVector3Array:
		return PackedVector3Array([b])


var sim := SimWorld.new()
var region := RegionSim.new()
var life := LifeSystem.new()
var player := Player.new()
var city := CityBuilder.Result.new()
var crime := Dispatch.new()
var phone := crime
var hud := crime
var consequences := Consequences.new()
var fails := 0
var checks := 0


func _ready() -> void:
	for n: Node in [sim, region, life, player]:
		n.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(n)
	player.game = self
	player.collision_layer = 2
	player.looks = {"sexo": "m"}
	Game.wanted = 0
	Game.money = 400
	sim.nav = SmallNav.new()
	sim.res = city
	city.index = WorldIndex.new()
	life.setup(self)
	# O teste fornece posições controladas. As reações de movimento aleatórias
	# são exercitadas em life_test, com a malha de navegação do mapa.
	life.cfg.estimulos.morte.respostas = []
	add_child(consequences)
	consequences.setup(self)
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		push_error(reason)
		fails += 1


func _person(age := 34) -> Person:
	var p := Person.new()
	p.first = "Teste"
	p.age = age
	p.id = sim.people.size()
	p.pos = Vector3.LEFT
	p.home_bid = 0
	p.home_unit = "101"
	p.needs = {"social": 1.0}
	sim.people.append(p)
	return p


func _run() -> void:
	var b := Building.new()
	b.bid = 0
	b.kind = "apartamentos"
	b.entrance_world = Vector3.BACK * 10
	b.units = {"101":{"beds":[1]}, "102":{"beds":[2]}, "comum":{"beds":[]}, "loja":{"beds":[]}}
	add_child(b)
	city.index.buildings.append(b)
	var p := _person()
	var other := _person()
	var kid := _person(12)
	var teen := _person(17)
	for minor: Person in [kid, teen]:
		_check(not consequences.talk(minor) and consequences.choices(minor).is_empty(), "Sem menu romântico para menor")
		for key in ["cafe", "namoro", "casamento"]:
			_check(not consequences.interact(minor, key), "Sem vínculo adulto com menor")
	_check(consequences.talk(p) and get_tree().paused, "Menu não abriu")
	await get_tree().process_frame
	await get_tree().process_frame
	_check(get_viewport().get_visible_rect().encloses(consequences._menu._card.get_global_rect()), "Menu fora da tela")
	consequences._menu._choose("conversa")
	_check(not get_tree().paused and p.relation_to(-1) == "conhecido", "Conversa não registrada")
	_check(not consequences.interact(p, "conversa"), "Repetição de conversa sem espera")
	_check(not consequences.interact(p, "casamento"), "Casamento pulou consentimento")
	var same := posmod(hash(p.id * 829 + 19), 100) < int(consequences.cfg.orientacao.mesmo_sexo_ate)
	p.sex = "m" if same else "f"
	p.rel[other.id] = {"tipo": "conjuge", "afeto": 1.0}
	_check(not consequences.interact(p, "cafe"), "Ignorou compromisso")
	p.rel.erase(other.id)
	Clock.advance(125)
	_check(consequences.interact(p, "conversa"), "Intervalo terminou")
	player.age = 17
	_check(not consequences.interact(p, "cafe"), "ActionGate ignorou idade")
	player.age = 31
	p.fear = 1
	_check(not consequences.interact(p, "cafe"), "Ignorou medo")
	p.fear = 0
	p.goal = {"act": "nocaute"}
	_check(not consequences.interact(p, "cafe"), "Ignorou inconsciência")
	p.goal = {}
	Game.money = 0
	_check(not consequences.interact(p, "cafe") and consequences.invite < 0, "Marcado sem saldo")
	Game.money = 400
	for i in 4:
		if i > 0:
			Clock.advance(1440.0)
		_check(consequences.interact(p, "cafe"), "Café %d" % i)
		_check(not consequences.interact(p, "cafe"), "Café repetido no mesmo dia")
		if i == 1:
			_check(not consequences.interact(p, "namoro"), "Não esperou os dias mínimos")
		if i == 2:
			_check(consequences.interact(p, "namoro"), "Namoro após encontros")
			_check(not consequences.interact(p, "casamento"), "Casamento no dia do namoro")
			_check(not player.has_key_for(b, "101"), "Chave entregue cedo")
	_check(Game.money == 400 - 4 * int(consequences.cfg.cafe_reais), "Despesa de café")
	Clock.advance(1440 * 6)
	_check(consequences.interact(p, "casamento"), "Proposta de casamento")
	_check(player.has_key_for(b, "101") and not player.has_key_for(b, "102"), "Chave de unidade")
	_check("Casamento" in consequences.relationship_text(), "Match")
	_check(not consequences.locate_partner().is_empty() and hud.waypoint == b.entrance_world and p.state == Person.WALK, "Trajeto de encontro")
	consequences.observe(b, "101")
	_check(crime.crimes == 0, "Cônjuge denunciado por invasão")
	var save: Dictionary = JSON.parse_string(JSON.stringify(consequences.snapshot()))
	_check(consequences.interact(p, "separar") and not player.has_key_for(b, "101"), "Chave após término")
	consequences.restore(save)
	_check(player.has_key_for(b, "101") and p.relation_to(-1) == "casamento", "Vínculo e chave no save")
	Bus.crime.emit("assalto", p.pos, player, p.id)
	_check(consequences.partner == -1 and not player.has_key_for(b, "101"), "Assalto não rompeu o casamento")
	_check(not consequences.interact(p, "conversa"), "Uma conversa apagou a agressão")
	consequences.restore(save)
	Clock.advance(1440 * 15)
	_check(not player.has_key_for(b, "101") and consequences.partner < 0, "Separação depois de abandono")
	_invasion()
	await _mourning()
	print("Consequências · %d verificações · %d falhas" % [checks, fails])
	get_tree().quit(1 if fails else 0)


func _invasion() -> void:
	var b := Building.new()
	b.bid = 1
	b.def = {"id": "mapa_45"}
	b.kind = "apartamentos"
	b.units = {"201": {"beds":[1]}, "202":{"beds":[2]}, "comum":{"beds":[]}, "loja":{"beds":[]}}
	add_child(b)
	city.index.buildings.append(b)
	sim.player_home = {"bid":1, "unit":"202"}
	var p := Person.new()
	p.id = RegionSim.ID0 + 45 * RegionSim.PER_BUILDING
	p.home_unit = "101"
	p.set_meta("predio", 45)
	p.set_meta("predio_atual", 45)
	p.set_meta("regiao", true)
	p.state = Person.AWAY
	region.by_id[p.id] = p
	region.by_building[45] = [p.id]
	for u in ["comum", "loja", "202"]:
		consequences.observe(b, u)
	_check(crime.crimes == 0, "Área comum, comércio ou a própria casa gerou invasão")
	# Trabalhando fora. Só vai descobrir o arrombamento ao voltar.
	p.set_meta("predio_atual", 123)
	var door := Door.new()
	door.building = b
	door.unit = "201"
	add_child(door)
	consequences.break_in(door)
	_check(life.calls.is_empty() and not consequences._damage.is_empty(), "Denúncia à distância")
	var pending: Dictionary = JSON.parse_string(JSON.stringify(consequences.snapshot()))
	consequences.restore(pending)
	p.set_meta("predio_atual", 45)
	Clock.advance(62)
	_check(life.calls.size() == 1 and consequences._damage.is_empty(), "Porta danificada esquecida")
	_check(crime.reports == 0 and p.relation_to(-1) != "inimigo", "Descoberta tardia identificou o autor")
	Clock.advance(12)
	consequences.observe(b, "201")
	consequences.observe(b, "201")
	_check(crime.crimes == 1 and crime.reports == 1, "Invasão precisa de uma única denúncia")
	_check(p.relation_to(-1) == "inimigo" and region.touched.has(p.id), "Morador não guardou a invasão")
	consequences.observe(null, "")
	consequences.break_in(door)
	consequences.observe(b, "201")
	_check(crime.crimes == 1 and crime.reports == 1, "Arrombamento contado novamente ao passar pela soleira")
	var save: Dictionary = JSON.parse_string(JSON.stringify(consequences.snapshot()))
	region.by_id.clear()
	p.rel.clear()
	consequences.restore(save)
	region.by_id[p.id] = p
	region.residents_ready.emit(45)
	_check(p.relation_to(-1) == "inimigo", "Faltou a memória da família que voltou à região")
	region.kill(p)
	var dead: Dictionary = JSON.parse_string(JSON.stringify(consequences.snapshot()))
	region.by_id.clear()
	p.state = Person.IDLE
	consequences.restore(dead)
	region.by_id[p.id] = p
	region.residents_ready.emit(45)
	_check(not p.alive(), "Morte esquecida após sair da cidade")


func _mourning() -> void:
	var victim := _person()
	var kin := _person()
	var away := _person()
	for p: Person in [kin, away, victim]:
		p.household = 0
	sim.households = [{"members":[victim.id, kin.id, away.id]}]
	victim.pos = Vector3.RIGHT * 2
	kin.pos = Vector3.RIGHT * 3
	away.pos = Vector3.RIGHT * 70
	for p: Person in sim.people:
		if p.household == -1:
			p.state = Person.AWAY
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = Vector3(0.2, 5, 4)
	shape.shape = cube
	wall.add_child(shape)
	wall.position = Vector3.RIGHT
	add_child(wall)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(not consequences.sees(kin, player.global_position), "Testemunha viu através da parede")
	wall.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(consequences.sees(kin, player.global_position), "Testemunha perdeu linha de visão")
	sim.kill(victim)
	_check(not victim.alive(), "Morte")
	_check(kin.relation_to(-1) == "inimigo" and away.relation_to(-1) != "inimigo", "Atribuição de autoria depende de presença")
	_check(consequences.record(kin).luto > Clock.day() and consequences.record(away).luto > Clock.day(), "Luto da família")
	_check(consequences.record(away).crime == "" and away.needs.social <= 0.3, "Família distante soube a autoria")
	_check(consequences.dossier(kin).size() >= 2, "Dossiê sem luto e vínculo")
