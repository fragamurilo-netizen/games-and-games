extends Node
## Pedidos digitados que viram tarefa: a pessoa levanta, vai, fala, faz e volta contando.
var bad := 0
var s: OfficeSim


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("FALHA ", what)


func _ready() -> void:
	var one := OS.get_environment("FIRMA")
	for company: String in (["agencia", "atendimento", "advocacia"] if one == "" else [one]):
		_company(company)
	print("OK tarefas pedidas em conversa" if bad == 0 else "FALHOU %d" % bad)
	get_tree().quit(bad)


func _fresh(company: String, seed := 21) -> void:
	s = OfficeSim.new()
	s.setup(company, "m", seed)
	for e: Employee in s.staff:
		e.estado.simpatia = 75.0
		e.estado.respeito = 75.0
		e.estado.estresse = 15.0
		e.estado.bexiga = 5.0
		e.estado.fome = 5.0
	run(20.0)


func run(minutes: float, until := Callable()) -> bool:
	var t := 0.0
	while t < minutes:
		s.tick(0.05)
		t += 0.05
		if not s.pending_event.is_empty():
			s.pending_event = {}
		if until.is_valid() and until.call():
			return true
	return not until.is_valid()


func worker(skip: Array = []) -> Employee:
	for e: Employee in s.staff:
		if e.present() and not e.ocupado_chefe and not e.talking and not e.id in skip and not e.doing("banheiro") and not e.doing("visitar_rh") and s.ai.papo.warmth(e, NpcMind.posture(e, s.day)) != "-":
			return e
	return null


func near(e: Employee) -> void:
	s.boss.pos = s._spot_near(e)
	s.boss.moving = false
	s.boss.sentado = false


func say(e: Employee, text: String) -> Dictionary:
	near(e)
	var r := s.ai.chat(e.id, text)
	s.ai.end_chat(e.id)
	print("  [%s] %s -> %s" % [e.apelido, text, r.get("fala", "")])
	return r


func _company(company: String) -> void:
	_fresh(company)
	print(company)
	# água entregue na mão
	var e := worker()
	var got := []
	s.errands.delivered.connect(func(id: String, item: String) -> void: got.append([id, item]))
	var ended := []
	s.errands.finished.connect(func(id: String, what: String) -> void: ended.append([id, what]))
	say(e, "me traz uma água por favor?")
	check(s.errands.busy(e), "aceitou a água")
	check(run(70.0, func() -> bool: return not got.is_empty()), "entregou a água")
	check(not got.is_empty() and got[0][1] == "agua" and e.pos.distance_to(s.boss.pos) < 2.4, "água na mão do chefe")
	run(6.0)
	check(not s.errands.busy(e) and not e.act.is_empty(), "voltou à rotina depois da água: " + str(e.act.get("id", "")))
	# recado com resposta
	e = worker()
	var o := worker([e.id])
	var before := s.log.size()
	say(e, "fala pro %s que a reunião de amanhã mudou pra tarde" % o.apelido)
	check(s.errands.busy(e), "aceitou o recado")
	var heard := {}
	run(80.0, func() -> bool:
		if o.fala != "" and e.pos.distance_to(o.pos) < 2.4 and e.talking:
			heard.answer = o.fala
		if heard.has("answer") and e.fala != "" and o.apelido in e.fala and e.pos.distance_to(s.boss.pos) < 3.6 and not e.talking:
			heard.back = e.fala
		return heard.has("back") or not s.errands.busy(e))
	print("     resposta: ", heard)
	check(heard.has("answer"), "colega respondeu ao recado")
	check(heard.has("back"), "voltou contando a resposta")
	check(not o.talking or o.partner != null or run(5.0), "colega solto")
	# chamar
	run(8.0)
	e = worker()
	o = worker([e.id])
	say(e, "chama o %s aqui pra mim" % o.apelido)
	var came := run(80.0, func() -> bool: return o.pos.distance_to(s.boss.pos) < 2.2 and s.errands.busy(o) and not o.moving)
	check(came, "a pessoa chamada veio")
	run(20.0)
	# lanche para todo mundo
	e = worker()
	var money := s.money
	say(e, "compra um lanche pra galera")
	check(s.errands.busy(e) and s.money < money, "lanche saiu do caixa")
	var out := run(30.0, func() -> bool: return e.status == "fora")
	check(out, "saiu para comprar")
	check(run(120.0, func() -> bool: return not s.errands.busy(e)), "voltou com o lanche")
	# acompanhar
	e = worker()
	say(e, "vem comigo")
	check(s.errands.busy(e), "aceitou acompanhar")
	run(1.0)
	s.boss.pos = s.layout.room_center(s.layout.room_at(s.layout.slot_of_owner("mesa_chefe", "chefe").pos))
	run(25.0)
	check(e.pos.distance_to(s.boss.pos) < 3.2, "acompanha você (%.1f m)" % e.pos.distance_to(s.boss.pos))
	say(e, "pode parar, volta pro seu canto")
	run(4.0)
	# limpar
	for i in 3:
		s.free.mark("papel", s.boss.pos + Vector3(0.4 * i, 0, 0.3))
	e = worker()
	say(e, "limpa essa sujeira aí")
	check(run(80.0, func() -> bool: return s.free.marks.is_empty()), "limpou tudo (%d)" % s.free.marks.size())
	# fim do expediente com tarefa pendente não trava ninguém
	_fresh(company, 5)
	s.hour = 17.6
	e = worker()
	say(e, "me traz uma água")
	run(240.0, func() -> bool: return s.day_over)
	check(s.day_over, "o dia fecha com tarefa em aberto")
