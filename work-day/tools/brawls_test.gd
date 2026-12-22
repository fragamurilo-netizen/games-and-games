extends Node
## Conflitos entre colegas e contra a chefia: quem vai tirar satisfação, bate-boca, empurrão, soco,
## turma do deixa-disso, intervenção, consequência e o boato que sobra.
var bad := 0
var s: OfficeSim
var verbose := OS.get_environment("VERB") != ""


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("FALHA ", what)


func _ready() -> void:
	_texts()
	for company: String in ["agencia", "atendimento", "advocacia"]:
		_company(company)
	_boss()
	_card()
	_rumors()
	_long()
	print("OK conflitos e boatos" if bad == 0 else "FALHOU %d" % bad)
	get_tree().quit(bad)


func _fresh(company: String, seed := 21) -> void:
	s = OfficeSim.new()
	s.setup(company, "m", seed)
	for e: Employee in s.staff:
		e.estado.bexiga = 5.0
		e.estado.fome = 5.0
	run(25.0)


func run(minutes: float, until := Callable(), keep := false) -> bool:
	var t := 0.0
	while t < minutes:
		s.tick(0.05)
		t += 0.05
		if not keep and not s.pending_event.is_empty() and s.pending_event.get("id", "") != "briga":
			s.pending_event = {}
		if until.is_valid() and until.call():
			return true
	return not until.is_valid()


func pair() -> Array:
	for a: Employee in s.staff:
		if not s.brawls.can(a):
			continue
		for b: Employee in s.staff:
			if a != b and s.brawls.can(b) and a.pos.distance_to(b.pos) < 14.0:
				return [a, b]
	return []


## Nenhum texto pode sair com marca sobrando.
func _texts() -> void:
	_fresh("agencia")
	var p := pair()
	check(not p.is_empty(), "duas pessoas livres")
	var a: Employee = p[0]
	var b: Employee = p[1]
	var raw := RegEx.create_from_string("[{}<>|@]|\\(a\\)")
	for m: Dictionary in s.brawls.data.motivos:
		s.brawls.fight = {"a": a.id, "b": b.id, "thing": "a caneca", "said": {}}
		for bank: String in ["abre", "nega", "aperta", "volta"]:
			for l: String in m[bank]:
				for w: Array in [[a.id, b.id], [b.id, a.id]]:
					var t := s.brawls.phrase(l, w[0], w[1])
					check(raw.search(t) == null, "marca em '%s'" % t)
	for bank: String in s.brawls.data.falas:
		for l: String in s.brawls.data.falas[bank]:
			check(raw.search(s.brawls.phrase(l, a.id, b.id)) == null, "marca em '%s'" % l)
	s.brawls.fight = {}
	for kind: String in s.rumors.data.tipos:
		var r := s.rumors.start(kind, a.id, {"com": b.id, "x": "uma vaga"})
		for l: String in s.rumors.data.tipos[kind].abre:
			var t := s.rumors.fill(l, r, a.id, b.id)
			check(raw.search(t) == null, "marca em '%s'" % t)
	s.rumors.list.clear()


func _company(company: String) -> void:
	_fresh(company)
	var p := pair()
	check(not p.is_empty(), company + ": par")
	var a: Employee = p[0]
	var b: Employee = p[1]
	for e: Employee in p:
		e.tracos.temperamento = 0.95
		e.tracos.empatia = 0.05
		e.tracos.orgulho = 0.9
		e.estado.estresse = 90.0
	var ended := [{}]
	var lines := {}
	s.brawls.finished.connect(func(r: Dictionary) -> void: ended[0] = r)
	check(s.brawls.provoke(a, b, "", 0.5), company + ": provoca")
	var stages := {}
	var close := [INF]
	run(90.0, func() -> bool:
		if s.brawls.fight.is_empty():
			return true
		stages[s.brawls.fight.stage] = true
		if s.brawls.fight.stage in ["bate_boca", "briga"]:
			close[0] = minf(close[0], a.pos.distance_to(b.pos))
		for e: Employee in s.staff:
			if e.fala != "" and s.brawls.holds(e) and not lines.has(e.fala):
				lines[e.fala] = true
				if verbose:
					print("   %s [%.2f] %s: %s" % [s.brawls.fight.stage, float(s.brawls.fight.heat), e.apelido, e.fala])
		return false)
	print("%s: %s x %s, %s, fases %s, %d falas, %s" % [company, a.apelido, b.apelido, ended[0].get("motivo", "?"), ",".join(PackedStringArray(stages.keys())), lines.size(), str(ended[0])])
	check(stages.has("bate_boca"), company + ": houve discussão")
	check(stages.has("briga"), company + ": dois esquentados chegam ao soco")
	check(close[0] > 0.35 and close[0] < 1.6, company + ": distância de conversa (%.2f)" % close[0])
	check(not ended[0].is_empty(), company + ": a cena acaba")
	check(s.brawls._held.is_empty(), company + ": ninguém fica preso")
	check(float(a.rel(b.id).amizade) < 0.0 or ended[0].get("fim") == "paz", company + ": sobrou mágoa")
	check(s.rumors.list.any(func(r: Dictionary) -> bool: return r.tipo in ["briga", "bate_boca"]), company + ": virou assunto")
	run(6.0, func() -> bool: return s.pending_event.get("id", "") == "briga")
	check(s.pending_event.get("id", "") == "briga", company + ": a decisão chega na chefia")
	if not s.pending_event.is_empty():
		check(s.pending_event.escolhas.size() >= 4, company + ": escolhas")
		s.choose(1)
	run(12.0)
	for e: Employee in p:
		check(e.gone() or not e.doing("briga"), company + ": voltou à vida")


## Contra a chefia: ameaça, soco, desvio, revide e recuo.
func _boss() -> void:
	_fresh("vendas")
	var e: Employee = pair()[0]
	s.boss.sentado = false
	s.boss.pose = "em_pe"
	s.boss.pos = s._spot_near(e)
	e.estado.estresse = 95.0
	e.tracos.temperamento = 1.0
	check(s.brawls.against_boss(e), "parte para cima")
	check(run(30.0, func() -> bool: return s.brawls.fight.get("stage", "") == "briga"), "chega ao soco na chefia")
	check(s.brawls.step_in("desviar") == "", "desvia")
	run(1.0)
	check(s.brawls.step_in("revidar") == "", "revida")
	run(1.0)
	run(25.0, func() -> bool: return s.brawls.fight.is_empty())
	check(s.brawls.fight.is_empty(), "a briga com a chefia acaba")
	run(8.0, func() -> bool: return s.pending_event.get("id", "") == "briga")
	check(s.pending_event.get("id", "") == "briga", "cartão da agressão")
	if not s.pending_event.is_empty():
		var i := 0
		for k in s.pending_event.escolhas.size():
			if s.pending_event.escolhas[k].texto.begins_with("Registrar"):
				i = k
		s.choose(i)
	run(20.0)
	check(e.mente.has("suspenso") or e.gone() or int(e.mente.get("return_day", 0)) > s.day, "agressor afastado")


## Separar e acalmar.
func _card() -> void:
	for how: String in ["separar", "gritar", "conversar", "apostar", "filmar", "incentivar"]:
		_fresh("estudio" if DB.companies.has("estudio") else "agencia", 33)
		var p := pair()
		for e: Employee in p:
			e.tracos.temperamento = 0.9
			e.tracos.empatia = 0.1
			e.estado.estresse = 85.0
			e.estado.respeito = 80.0
		s.brawls.provoke(p[0], p[1], "encarando", 0.4)
		check(run(60.0, func() -> bool: return s.brawls.fight.get("stage", "") in ["bate_boca", "briga"]), how + ": começou")
		s.boss.sentado = false
		s.boss.moving = false
		s.boss.pos = s._spot_near(p[0])
		var why := s.brawls.step_in(how)
		check(why == "", "%s: aceito (%s)" % [how, why])
		var steps := 0
		while not s.brawls.fight.is_empty() and steps < 40:
			run(1.6)
			if how in ["separar", "gritar", "conversar"]:
				s.brawls.step_in(how)
			steps += 1
		check(s.brawls.fight.is_empty(), how + ": termina")
		s.pending_event = {}


## O boato anda, muda opinião, chega no citado e vira cobrança.
func _rumors() -> void:
	_fresh("agencia", 55)
	var p := pair()
	var about: Employee = p[0]
	var teller: Employee = p[1]
	for e: Employee in s.staff:
		e.tracos.sociabilidade = maxf(0.6, e.tracos.sociabilidade)
	s.rumors.start("site_adulto", about.id, {"forca": 1.0, "sabem": [teller.id]})
	var from := s.rumors.reach(s.rumors.list[0])
	run(240.0)
	var r: Dictionary = s.rumors.list.filter(func(x: Dictionary) -> bool: return x.tipo == "site_adulto")[0]
	print("boato: %d%% → %d%% do andar, contado %d vezes, citado sabe: %s" % [roundi(from * 100), roundi(s.rumors.reach(r) * 100), s.rumors.spread, r.sabem.has(about.id)])
	check(s.rumors.reach(r) > from + 0.1, "o boato se espalha")
	# Aviso ao citado
	var friend: Employee = null
	for e: Employee in s.staff:
		if e != about and e != teller and e.present():
			friend = e
			break
	r.sabem[friend.id] = {"de": teller.id, "dia": s.day, "cre": true}
	r.sabem.erase(about.id)
	var trust := float(about.rel(teller.id).amizade)
	about.tracos.temperamento = 0.9
	about.mente.erase("atrito")
	s.rumors.landed(friend, about, {"boato": r.id, "modo": "aviso", "de": teller.id})
	check(float(about.rel(teller.id).amizade) < trust, "descobriu quem espalhou")
	check(about.mente.get("atrito", {}).get("com", "") == teller.id and about.mente.atrito.motivo == "fofoca", "guardou para cobrar")
	var back := Rumors.new()
	back.setup(s)
	back.from_save(JSON.parse_string(JSON.stringify(s.rumors.to_save())))
	check(back.list.size() == s.rumors.list.size() and back.list[0].sabem.size() == s.rumors.list[0].sabem.size(), "salva e volta")
	s.social.rumors = s.rumors


## Cinco dias sem ninguém mexer: conflitos aparecem com parcimônia e nada trava.
func _long() -> void:
	for company: String in ["agencia", "atendimento"]:
		_fresh(company, 77)
		var fights := [0, 0]
		s.brawls.finished.connect(func(r: Dictionary) -> void:
			fights[0] += 1
			fights[1] += int(r.socos > 0))
		var told := 0
		for d in 5:
			var n := 0
			while not s.day_over and n < 40000:
				s.tick(0.1)
				n += 1
				if not s.pending_event.is_empty():
					if s.pending_event.get("id", "") == "briga":
						s.choose(0)
					else:
						s.pending_event = {}
			told += s.rumors.spread
			check(s.day_over, "%s: o dia %d termina" % [company, s.day])
			s.next_day()
		print("%s em 5 dias: %d conflitos (%d com soco), %d fofocas em %d conversas, %d assuntos" % [company, fights[0], fights[1], told, s.social.completed, s.rumors.list.size()])
		check(fights[0] <= 9 and fights[1] <= 4, company + ": conflito é exceção, não rotina")
		check(told >= 5 and told < s.social.completed * 0.6, company + ": fofoca é parte da conversa")
		for r: Dictionary in s.rumors.list:
			if verbose:
				print("   ", r.tipo, " ", s.rumors._name(r.sobre), " ", s.rumors._name(r.com), " ", roundi(s.rumors.reach(r) * 100), "%")
