extends Node
## Computadores de verdade: o que cada um abre, quem esconde, quem é pego, o que a chefia pode fazer
## com isso, colega que vem ver, vírus, rede bloqueada, vigilância e o peso disso na produção.
var bad := 0
var s: OfficeSim
var raw := RegEx.create_from_string("[{}<>|@]|\\(a\\)|<null>")


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("FALHA ", what)


func _ready() -> void:
	var only := OS.get_environment("SO")
	for part: String in ["telas", "textos", "esconde", "flagra", "acoes", "colegas", "virus", "rede", "salvar", "dia"]:
		if only == "" or part in only.split(","):
			call("_" + part)
	print("OK computadores" if bad == 0 else "FALHOU %d" % bad)
	get_tree().quit(bad)


func _fresh(company := "agencia", seed := 21, warm := 40.0) -> void:
	s = OfficeSim.new()
	s.setup(company, "m", seed)
	for e: Employee in s.staff:
		e.estado.bexiga = 5.0
		e.estado.fome = 5.0
	s.pcs.data = s.pcs.data.duplicate(true)
	s.pcs.data.ritmo.tentacao = "0"
	run(warm)


func run(minutes: float, until := Callable()) -> bool:
	var t := 0.0
	while t < minutes:
		s.tick(0.05)
		t += 0.05
		s.pending_event = {}
		if until.is_valid() and until.call():
			return true
	return not until.is_valid()


## Alguém sentado e sozinho com a própria tela.
func seated(skip: Array = []) -> Employee:
	for e: Employee in s.staff:
		if s.pcs.at_desk(e) and not e in skip and s.free._idle(e):
			return e
	return null


## Prende a pessoa na cadeira durante o teste.
func pin(e: Employee) -> void:
	e.estado.bexiga = 2.0
	e.estado.fome = 2.0
	e.estado.energia = 90.0
	e.act.ate = s.abs_min + 200.0


func boss_at(p: Vector3) -> void:
	s.boss.sentado = false
	s.boss.moving = false
	s.boss.path = PackedVector3Array()
	s.boss.pose = "em_pe"
	s.boss.task = {}
	s.boss.pos = p


# ------------------------------------------------------------------ telas e textos

func _telas() -> void:
	_fresh()
	var e := seated()
	check(e != null, "alguém sentado")
	check(s.pcs.frame(e).is_empty() and s.pcs.focus(e) == 1.0, "sem distração a tela é a do trabalho")
	for id: String in s.pcs.data.apps:
		var a := s.pcs.app(id)
		s.pcs.open(e, id, 30.0)
		var f := s.pcs.frame(e)
		check(str(f.layout) == "web/" + id and str(f.app) != "" and str(f.tela) != "", id + ": quadro para o monitor")
		check(s.pcs.focus(e) == float(a.rende), id + ": rende %.2f" % s.pcs.focus(e))
		for l: Array in f.papo:
			check(raw.search(str(l[1])) == null and str(l[1]).strip_edges() != "", "%s: marca em '%s'" % [id, l[1]])
		s.abs_min += 6.0
		s.pcs.frame(e)
		s.pcs.close(e)
		check(not s.pcs.use.has(e.id), id + ": fecha")


func _textos() -> void:
	_fresh()
	var e := seated()
	var banks: Array = []
	for group: String in ["reacao", "desculpa", "confessa", "fala_chefia", "entre_eles"]:
		_banks(s.pcs.data[group], group, banks)
	check(banks.size() > 60, "bancos de fala: %d" % banks.size())
	for b: Array in banks:
		check(b[1].size() >= 1, b[0] + " vazio")
		for i in b[1].size():
			var t := s.pcs._line(b[1], e, {"nome": "Paula", "app": "Fuxico"})
			check(raw.search(t) == null and t.length() < 150, "%s: '%s'" % [b[0], t])
	for id: String in s.pcs.data.chefia:
		check(s.pcs.has_method("_do_" + id), "ação sem regra: " + id)


func _banks(v: Variant, path: String, out: Array) -> void:
	if v is Array:
		out.append([path, v])
	elif v is Dictionary:
		for k: String in v:
			_banks(v[k], path + "/" + k, out)


# ------------------------------------------------------------------ chefia chegando

## De frente quase todo mundo vê a chefia e troca de janela; de fininho por trás, quase ninguém.
func _esconde() -> void:
	var seen := [0, 0]
	var tries := 10
	for how in 2:
		for k in tries:
			if k % 5 == 0:
				_fresh("agencia", 40 + k)
			var e := seated()
			if e == null:
				continue
			pin(e)
			e.estado.medo = 60.0
			s.pcs.card = {}
			s.pcs.open(e, "blocos", 60.0)
			if how == 0:
				boss_at(e.pos + s.pcs._fwd(e) * 3.2)
			else:
				boss_at(s.pcs.view_spot(e))
				s.boss.pose = "esgueirar"
			run(1.2)
			seen[how] += int(s.pcs.on(e).is_empty())
			s.pcs.close(e)
			boss_at(s.layout.entrance)
	print("trocou de tela: de frente %d/%d, por trás %d/%d" % [seen[0], tries, seen[1], tries])
	check(seen[0] >= 6 and seen[1] <= 5, "quem está de costas é pego")


func _flagra() -> void:
	_fresh("agencia", 61)
	var e := seated()
	pin(e)
	e.estado.medo = 5.0
	s.pcs.open(e, "cobrinha", 60.0)
	boss_at(e.pos - s.pcs._fwd(e) * 5.0)
	var got := [""]
	s.pcs.caught.connect(func(id: String) -> void: got[0] = id)
	check(s.pcs.peek(e.id) == "", "dá para espiar")
	check(s.boss.pose == "esgueirar" or s.pcs.card.mode != "indo", "vai de fininho")
	run(6.0, func() -> bool: return got[0] != "")
	check(got[0] == e.id and s.pcs.card.mode in ["tela", "trocou"], "chegou e viu (%s)" % s.pcs.card.get("mode", ""))
	check(s.pcs.options().size() >= 3, "tem o que fazer")
	# Ninguém enrolando: a pessoa está trabalhando e a chefia fica sem graça.
	s.pcs.card = {}
	boss_at(s.layout.entrance)
	run(3.0)
	var o := seated([e])
	pin(o)
	boss_at(s.pcs.view_spot(o))
	check(s.pcs.peek(o.id) == "", "espia quem trabalha")
	run(2.0)
	check(s.pcs.card.get("mode", "") == "trabalha", "vê o trabalho de verdade")
	check(s.pcs.options().any(func(x: Dictionary) -> bool: return x.id == "elogiar"), "pode elogiar")


## Todas as opções de todas as telas têm efeito, fala e fim.
func _acoes() -> void:
	_fresh("agencia", 7)
	var done := {}
	for id: String in ["rede", "blocos", "aposta", "vagas", "freela", "adulto", "emails", "maquia", "grupo", "bolao", "robo", "paquera"]:
		var e := seated()
		if e == null:
			run(6.0)
			e = seated()
		if e == null:
			check(false, id + ": ninguém sentado")
			continue
		var list: Array = []
		var k := 0
		while k == 0 or k < list.size():
			pin(e)
			s.brawls.fight = {}
			s.free._visual.erase(e.id) if "_visual" in s.free else null
			s.pcs.off.erase(e.id)
			s.pcs.open(e, id, 60.0)
			boss_at(s.pcs.view_spot(e))
			s.pcs._spot(e, s.pcs.use[e.id])
			list = s.pcs.options()
			var pick: String = list[k].id
			var why := s.pcs.act(pick)
			check(why == "", "%s/%s aceito (%s)" % [id, pick, why])
			if pick == "juntar":
				check(s.pcs.card.mode == "junto", id + ": sentou junto")
				run(6.4)
			check(s.pcs.card.is_empty() or s.pcs.card.result != "", "%s/%s tem resultado" % [id, pick])
			done[pick] = true
			run(2.2)
			check(pick in ["fingir", "comissao", "elogiar"] or s.pcs.on(e).is_empty(), "%s/%s encerra a tela" % [id, pick])
			s.pcs.card = {}
			if e.gone() or not s.pcs.at_desk(e):
				e = seated()
				if e == null:
					break
			k += 1
	var e := seated()
	if e != null:
		s.pcs.spent[e.id] = {"rede": 32.0}
		s.pcs.off.erase(e.id)
		boss_at(s.pcs.view_spot(e))
		s.pcs.card = {"id": e.id, "mode": "trocou", "since": s.abs_min, "app": "", "secret": "", "result": "", "done": false}
		check(s.pcs.act("historico") == "" and s.pcs.card.result.contains("32"), "o histórico entrega")
		done.historico = true
	for a: String in s.pcs.data.chefia:
		check(done.has(a) or a in ["elogiar"], "ação nunca usada: " + a)
	check(s.pcs.catches.size() > 20, "flagras anotados")


# ------------------------------------------------------------------ colegas

func _colegas() -> void:
	_fresh("agencia", 90)
	boss_at(s.layout.entrance)
	var came := 0
	var sat := 0
	for k in 6:
		var e := seated()
		if e == null:
			run(10.0)
			continue
		pin(e)
		var q := s.pcs.open(e, "video", 25.0)
		q.share = s.abs_min + 0.5
		run(1.0)
		if q.with.is_empty():
			s.pcs.close(e)
			run(8.0)
			continue
		came += 1
		var o: Employee = s.by_id[q.with[0]]
		if run(5.0, func() -> bool: return not o.moving and o.pos.distance_to(e.pos) < 2.2 and s.pcs.sees_screen(o.pos, e, 3.5)):
			sat += 1
		run(12.0)
		s.pcs.close(e)
		run(3.0)
		check(not s.errands.busy(o) or s.errands.of(o).get("id", "") != "ver_tela" if s.errands.has_method("of") else true, "volta para o lugar")
	print("chamou o colega %d vezes, %d chegaram atrás da cadeira" % [came, sat])
	check(came >= 2 and sat >= 1, "o colega vem ver")
	# Quem não gosta de ver site adulto reage.
	var a := seated()
	var o2 := seated([a])
	pin(a)
	o2.tracos.etica = 1.0
	o2.tracos.excessos = 0.0
	var before := float(o2.rel(a.id).amizade)
	s.pcs.open(a, "adulto", 20.0)
	s.pcs._disgust(o2, a, false)
	check(float(o2.rel(a.id).amizade) < before - 5.0 and not s.pcs.use.has(a.id), "a tela adulta custa a amizade e fecha")


func _virus() -> void:
	_fresh("desenvolvimento" if DB.companies.has("desenvolvimento") else "agencia", 12)
	var e := seated()
	pin(e)
	s.pcs.infect(e, "adulto")
	check(s.pcs.frame(e).tela == "virus" and s.pcs.focus(e) == 0.0 and s.pcs.body(e) == "panico", "vírus para a máquina")
	check(run(70.0, func() -> bool: return not s.pcs.ills.has(e.id)), "alguém limpa ou passa sozinho")


func _rede() -> void:
	_fresh("agencia", 31)
	var e := seated()
	pin(e)
	s.pcs.open(e, "blocos", 50.0)
	s.pcs.block("jogos", true)
	check(not s.pcs.use.has(e.id) and "jogos" in s.pcs.blocked, "bloquear derruba o jogo")
	e.tracos.disciplina = 1.0
	for k in 60:
		var pick := s.pcs._choose(e, s.pcs._vars(e))
		check(pick == "" or s.pcs.app(pick).cat != "jogos", "não abre o que está bloqueado")
	s.pcs.monitor(true, false)
	s.pcs.open(e, "rede", 50.0)
	var msg := s.pcs.popup(e.id)
	check(msg.contains("Fuxico") and s.pcs.told and s.pcs.frame(e).tela == "recado", "o recado assusta e entrega a vigilância")
	check(s.pcs.popup(e.id).contains("acabou"), "sem metralhar recado")
	run(8.0)
	check(s.pcs.frame(e).is_empty(), "o recado some")
	for k in 3:
		s.pcs.catches.push_front({"dia": s.day, "hora": "10:00", "quem": e.id, "app": "rede", "prova": true})
	check(s.hr.has_cause(e), "três provas sustentam justa causa")
	var before: Dictionary = {}
	for o: Employee in s.staff:
		before[o.id] = o.v("simpatia")
	s.pcs.told = false
	s.pcs._leaked()
	check(s.staff.all(func(o: Employee) -> bool: return not o.present() or o.v("simpatia") <= before[o.id]), "descobrir a espionagem custa simpatia")
	check(s.rumors.list.any(func(r: Dictionary) -> bool: return r.tipo == "chefe_espia"), "vira assunto")


func _salvar() -> void:
	_fresh("agencia", 5)
	var e := seated()
	s.pcs.block("redes", true)
	s.pcs.monitor(true, true)
	s.pcs.open(e, "freela", 20.0)
	boss_at(s.pcs.view_spot(e))
	s.pcs._spot(e, s.pcs.use[e.id])
	check(s.pcs.act("print") == "", "fotografa a tela")
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.pcs.to_save()))
	var t := OfficeSim.new()
	t.setup("agencia", "m", 5)
	t.pcs.from_save(d)
	check(t.pcs.blocked == ["redes"] and t.pcs.watching and t.pcs.told and t.pcs.catches.size() == 1 and t.pcs.catches[0].prova, "volta do save")
	t.pcs.from_save({"bloqueio": ["nada", 3], "flagras": [{"app": "x"}, 7]})
	check(t.pcs.blocked.is_empty() and t.pcs.catches.is_empty(), "save estragado não derruba")


# ------------------------------------------------------------------ o peso no dia

func _dia() -> void:
	var firms := OS.get_environment("FIRMA").split(",", false)
	var days := 1 if firms.is_empty() else 2
	for company: String in (["agencia", "atendimento"] if firms.is_empty() else Array(firms)):
		var made := [0.0, 0.0]
		var note := ""
		for with_fun in 2:
			s = OfficeSim.new()
			s.setup(company, "m", 77)
			s.pcs.data = s.pcs.data.duplicate(true)
			if with_fun == 0:
				s.pcs.data.ritmo.tentacao = "0"
			var opened := {}
			var ills := 0
			for d in days:
				var n := 0
				while not s.day_over and n < 40000:
					s.tick(0.1)
					n += 1
					s.pending_event = {}
					for id: String in s.pcs.use:
						opened[s.pcs.use[id].app] = true
					ills = maxi(ills, s.pcs.ills.size())
				check(s.day_over, "%s: o dia %d termina" % [company, s.day])
				for e: Employee in s.staff:
					made[with_fun] += e.produzido_hoje
				if with_fun == 1:
					var off := 0.0
					var top := 0.0
					var work := 0.0
					for e: Employee in s.staff:
						off += s.pcs.minutes(e)
						top = maxf(top, s.pcs.minutes(e))
						work += e.trabalho_min_hoje
					note += "  dia %d: %.0f min/pessoa (maior %.0f), %.0f%% do tempo de mesa;" % [s.day, off / s.staff.size(), top, 100.0 * off / maxf(1.0, work)]
					check(off / s.staff.size() < 75.0, company + ": ninguém trabalha?")
				if d < days - 1:
					s.next_day()
			if with_fun == 1:
				note += "  %d telas abertas, %d apps diferentes, %d escondidas, %d assuntos hoje" % [s.pcs.opened, opened.size(), s.pcs.hidden, s.pcs.tales]
				check(opened.size() >= 8, company + ": variedade de telas")
		var keep: float = made[1] / maxf(1.0, made[0])
		print("%s: produção %.0f%% da ideal.%s" % [company, keep * 100.0, note])
		check(keep > 0.76 and keep < 1.12, company + ": distração pesa sem quebrar a empresa")
