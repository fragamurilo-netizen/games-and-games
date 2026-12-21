extends Node
## Ações livres, reações, metas do dia e campanha salva, sem abrir a janela do jogo.
var bad := 0


func ok(cond: bool, what: String) -> void:
	if not cond:
		bad += 1
		printerr("FALHOU: ", what)


func _sim() -> OfficeSim:
	var s := OfficeSim.new()
	s.setup("agencia", "m", 77)
	s.persistent = true
	for i in 400:
		s.tick(0.5)
		if s.staff.filter(func(e: Employee) -> bool: return s.free.reachable(e)).size() >= 8:
			break
	return s


func _run(s: OfficeSim, minutes: float) -> void:
	var left := minutes
	while left > 0.0:
		if not s.pending_event.is_empty():
			s.choose(0)
		s.tick(0.1)
		left -= 0.1


func _ready() -> void:
	var s := _sim()
	var free = s.free
	ok(s.goals.goals.size() == 3, "três metas no primeiro dia")
	ok(free.level() == 0, "o dia começa calmo")
	var people := s.staff.filter(func(e: Employee) -> bool: return free.reachable(e))
	ok(people.size() >= 8, "equipe presente: %d" % people.size())
	var got := {}
	free.burst.connect(func(kind: String, _a: Vector3, _t: String) -> void: got[kind] = true)
	var tallies := {}
	free.performed.connect(func(id: String, t: Dictionary) -> void: tallies[id] = t.duplicate())
	# Toda ação da paleta funciona, tem corpo no chefe e termina sozinha.
	for a: Dictionary in free.data.acoes:
		if a.has("confronto"):
			continue
		var e: Employee = people[(hash(a.id) & 0xffff) % people.size()]
		s.money = 50000.0
		_run(s, 0.1)
		s.boss.pos = e.pos + Vector3(0.9, 0, 0.0)
		var why: String = free.perform(a.id, "" if a.alvo == "nao" else e.id)
		ok(why == "", "%s: %s" % [a.id, why])
		var seen := false
		for i in 160:
			_run(s, 0.1)
			seen = seen or not free.visual(free.BOSS).is_empty()
			if seen and free.visual(free.BOSS).is_empty() and free.shots.is_empty():
				break
		ok(seen, "o chefe se mexe em " + a.id)
		ok(free.visual(free.BOSS).is_empty(), a.id + " termina")
		_run(s, 8.0)
	ok(tallies.size() >= 14, "ações resolvidas: %s" % [tallies.keys()])
	ok(free.chaos > 0.0, "o caos sobe")
	ok(not free.marks.is_empty(), "objetos ficam no chão")
	for k: String in ["onda", "nuvem", "tapa"]:
		ok(got.has(k), "efeito " + k)
	# Rancor e revide.
	var v: Employee = people[0]
	for i in 4:
		s.boss.pos = v.pos + Vector3(0.9, 0, 0)
		free.perform("tapa", v.id)
		_run(s, 6.0)
	ok(free.grudge(v) > 0.0, "tapa deixa rancor")
	# Guerra de papel.
	free.chaos = 99.0
	s.boss.pos = v.pos + Vector3(2.0, 0, 0)
	free.perform("bolinha", v.id)
	_run(s, 5.0)
	ok(free.at_war(), "a guerra começa aos 100")
	ok(free.focus() < 1.0, "guerra derruba o foco")
	_run(s, 60.0)
	ok(not free.at_war(), "a guerra acaba")
	# Roda de dança: alguém larga a mesa, chega e depois volta a decidir sozinho.
	free.chaos = 0.0
	for e: Employee in s.staff:
		e.mente.erase("zoeira")
		e.estado["humor"] = 90.0
		e.estado["estresse"] = 5.0
	var joined := {}
	for i in 5:
		free.perform("dancar")
		for k in 90:
			_run(s, 0.1)
			for e: Employee in s.staff:
				if e.doing("roda") and not e.moving and not free.visual(e.id).is_empty():
					joined[e.id] = true
	ok(joined.size() >= 1, "alguém entra na roda")
	_run(s, 25.0)
	ok(s.staff.filter(func(e: Employee) -> bool: return e.doing("roda")).size() <= 2, "a roda se desfaz")
	# Meta contada até o fim paga uma vez.
	s.goals.new_day()
	var g: Dictionary = s.goals.goals[2]
	var cash := s.money
	s.goals.count(g.conta, 99.0)
	ok(g.ok and s.money > cash, "meta paga")
	cash = s.money
	s.goals.count(g.conta, 99.0)
	ok(s.money == cash, "meta não paga duas vezes")
	# Salvar e retomar.
	CampaignSave.erase("agencia", "m")
	s.day_over = true
	ok(CampaignSave.store(s, "noite"), "campanha gravada")
	var saved := CampaignSave.load_for("agencia", "m")
	ok(not saved.is_empty(), "campanha lida")
	var again := OfficeSim.new()
	again.setup("agencia", "m", 77)
	CampaignSave.restore(again, saved)
	ok(again.day == s.day and is_equal_approx(again.money, s.money), "dia e caixa iguais")
	ok(again.goals.stars_total == s.goals.stars_total, "estrelas iguais")
	CampaignSave.erase("agencia", "m")
	ok(CampaignSave.load_for("agencia", "m").is_empty(), "campanha apagada")
	print("zoeira_test: ", "TUDO CERTO" if bad == 0 else "%d falhas" % bad)
	get_tree().quit(1 if bad else 0)
