extends Node
## Caminhada real da chefia até o móvel, escore, reserva e deslocamento dos convidados.
var checks := 0
var failed := 0
var sim: OfficeSim
var objects: OfficeObjects


func _ready() -> void:
	for cid: String in ["agencia","advocacia","atendimento"]:
		_fixture(cid)
		_table()
		_fixture(cid)
		_table(true)
		_fixture(cid)
		_seats()
		_fixture(cid)
		_screen()
		_fixture(cid)
		_water()
		_fixture(cid)
		_lunch()
		_fixture(cid)
		_lunch(true)
		print(cid, " · pausas coletivas · ", checks, " verificações · ", failed, " falhas")
	get_tree().quit(1 if failed else 0)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(str(sim.company.id) + " " + message)


func _fixture(cid: String) -> void:
	sim = OfficeSim.new()
	sim.setup(cid, "m", 77)
	sim._next_check = INF
	sim.hour = 12.1
	sim.ai.dinner._today = sim.day
	sim.ai.dinner._opens = 20.0
	sim.boss.sentado = false
	objects = OfficeObjects.new()
	objects.setup(sim.layout)
	for e: Employee in sim.staff:
		sim._release(e)
		e.status = "casa"
		e.chegada_h = 18.0
		e.moving = false
		e.fala = ""
		e.mente.erase("peer_plan")
		e.mente.erase("abordagem")
		sim.ai._next_scan[e.id] = INF


func _use(recipe: String, room: String = "", zone: String = "") -> bool:
	for obj: Dictionary in objects.targets:
		if obj.recipe != recipe:
			continue
		var spec: Dictionary = obj.spec
		if zone != "":
			for def: Dictionary in obj.spec.get("zonas", []):
				if def.tag == zone:
					spec = def
		if not objects.use(sim, obj.index, spec).is_empty():
			continue
		if room != "" and sim.boss.task.service != room:
			sim._boss_release_service()
			continue
		for j in 100:
			sim.abs_min += 0.25
			sim._boss_update(0.25)
			if sim.boss.task.get("service_stage") == "using":
				return true
	return false


func _advance(minutes: float) -> void:
	for i in roundi(minutes * 4):
		sim.tick(0.25)


func _near(e: Employee, room: String) -> void:
	e.status = "presente"
	e.pos = sim.layout.room_center(room)
	e.act = DB.activities.trabalhar
	e.phase = "fazendo"
	e.act_left = 80
	e.estado.medo = 3
	e.estado.estresse = 35
	e.estado.fome = 90
	e.estado.bexiga = 10
	e.estado.social = 85


func _table(interrupt := false) -> void:
	_check(_use("mesa_redonda", "K"), "mesa acessível")
	var a := sim.staff[0]
	var b := sim.staff[1]
	var c := sim.staff[2]
	for e: Employee in [a,b,c]:
		_near(e, "K")
	_check(sim.lounge.gathering.room == "K", "convite local")
	c.mente.tarefa = {"id":"test"}
	_check(sim.lounge.option(sim,c).is_empty(), "não interrompe tarefa")
	c.mente.erase("tarefa")
	c.estado.bexiga = 99
	_check(sim.lounge.option(sim,c).is_empty(), "necessidades têm prioridade")
	c.estado.bexiga = 10
	a.rel(b.id).amizade = 45
	b.rel(a.id).amizade = 45
	var seat: int = sim.boss.task.slot.i
	var distance := a.pos.distance_to(sim.boss.pos)
	for e: Employee in [a,b]:
		sim._decide(e)
		_check(e.moving and e.slot.get("room") == "K" and e.act.has("session"), "aceita a refeição")
		_check(sim.reserved.get(e.slot.get("i",-1)) == e.id and e.slot.i != seat, "vaga própria")
	_check(is_equal_approx(distance,a.pos.distance_to(sim.boss.pos)), "não teleporta")
	_check(sim.lounge.option(sim,c).is_empty(), "até dois convidados")
	_check(not DB.activities.almocar.has("session"), "receita intacta")
	if interrupt:
		for i in 65:
			_advance(0.25)
			if sim.lounge.last.has("reply_at"):
				break
		_check(sim.lounge.last.has("reply_at"), "bate-papo começou antes da interrupção")
		b.rel(a.id).blocked = true
		_advance(4.0)
		_check(not sim.lounge.last.get("answered", false), "bloqueio interrompe o papo")
		_check(a.rel(b.id).amizade == 45 and b.rel(a.id).amizade == 45, "conversa interrompida não premia")
		return
	_advance(15.0)
	_check(not sim.reserved.has(seat) and sim.boss.task.is_empty(), "chefia libera a cadeira")
	_check(sim.lounge.last.guests.size() == 2, "ambos chegaram ao encontro")
	_check(sim.lounge.last.get("answered", false), "resposta em outra rodada")
	_check(a.rel(b.id).amizade == 47 and b.rel(a.id).amizade == 47, "afinidade só uma vez")
	_advance(20.0)
	_check(sim.lounge.gathering.is_empty(), "convite expirado")


func _seats() -> void:
	for recipe: String in ["sofa", "poltrona", "puff", "mesa_centro", "estante","sinuca","bancada_copa"]:
		if not objects.targets.any(func(obj: Dictionary) -> bool: return obj.recipe == recipe):
			continue
		var room := "A" if sim.company.id == "advocacia" and recipe == "poltrona" else ""
		_check(_use(recipe,room), recipe)
		var private := OfficePerception._private_room(sim.layout, sim.boss.task.service)
		_check(sim.boss.task.has("lounge") != private, "privacidade e ação de " + recipe)
		var before := Campanha.needs.duplicate()
		_advance(1.0)
		sim._boss_release_service()
		_check(Campanha.needs == before and sim.lounge.gathering.is_empty(), "cancelamento sem crédito")
	_check(_use("bancada_copa", "K", "pia_copa"), "pia da copa")
	_check(sim.boss.task.lounge.kind == "wash", "pia distinta de café")
	_advance(5.0)
	_check(_use("bancada_copa", "K", "microondas"), "micro-ondas")
	_check(not sim.boss.task.has("lounge"), "micro-ondas não serve café")


func _screen() -> void:
	_check(_use("tv_parede","M"), "TV")
	var i: int = sim.boss.task.slot.furn
	var a := sim.staff[0]
	_near(a, "M")
	a.pos = sim.boss.pos + Vector3(0,0,0.1)
	a.tracos.disciplina = 0.95
	_advance(2)
	_check(sim.lounge.screens[i] and sim.boss.task.lounge.disturbed and not a.fala.is_empty(), "volume incomoda quem trabalha")
	_advance(3)
	_check(_use("tv_parede","M"), "TV de novo")
	_check(not sim.lounge.screens[i] and not sim.boss.task.has("lounge"), "desligar não dá bônus")


func _water() -> void:
	Campanha.needs.sede = 0.7
	_check(_use("bebedouro"), "água")
	_advance(5)
	_check(Campanha.need("sede") < 0.7, "efeito no jogador")
	var first := Campanha.need("sede")
	_check(_use("bebedouro"), "segundo uso")
	_advance(5)
	_check(is_equal_approx(first,Campanha.need("sede")), "sem duplicar o efeito")


func _lunch(cool := false) -> void:
	Campanha.needs.fome = 0.9
	Campanha.needs.humor = 0.3
	var storage := "frigobar" if sim.company.id == "advocacia" else "geladeira"
	_check(_use(storage), "acesso à marmita")
	_advance(1.0)
	sim._boss_release_service()
	_check(sim.lounge.lunch.is_empty(), "cancelou sem pegar")
	_check(_use(storage), "retira marmita")
	_advance(5.0)
	_check(sim.lounge.lunch.get("step") == "ready", "marmita retirada")
	_check(_use("bancada_copa", "K", "microondas"), "acesso ao micro-ondas")
	_advance(5.0)
	var until: float = sim.lounge.lunch.hot_until
	_check(until > sim.abs_min, "marmita quente")
	_check(_use("bancada_copa", "K", "microondas"), "micro-ondas repetido")
	_advance(5.0)
	_check(until == sim.lounge.lunch.hot_until, "não reinicia relógio")
	if cool:
		_advance(31.0)
	_check(_use("mesa_redonda","K"), "almoço")
	_advance(5.0)
	_check(sim.lounge.lunch.step == "eaten", "marmita consumida")
	if cool:
		_check(is_equal_approx(Campanha.need("fome"), 0.61) and is_equal_approx(Campanha.need("humor"), 0.3), "esfriou antes do almoço")
	else:
		_check(Campanha.need("fome") < 0.6 and Campanha.need("humor") > 0.3, "prato quente")
	_check(_use(storage), "volta à geladeira")
	_advance(5.0)
	_check(sim.lounge.lunch.step == "eaten", "uma marmita por dia")
