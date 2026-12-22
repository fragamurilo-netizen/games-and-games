extends Node
## Rádio-corredor: o boato nasce, anda, muda opinião, chega ao citado e vira cobrança. Também mede
## conflitos e fofocas em vários dias seguidos (FIRMA=empresa mede só uma).
var bad := 0
var s: OfficeSim
var verbose := OS.get_environment("VERB") != ""


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("FALHA ", what)


func _ready() -> void:
	var firms := OS.get_environment("FIRMA").split(",", false)
	if firms.is_empty() or "boatos" in firms:
		_rumors()
	for company: String in (["agencia", "atendimento"] if firms.is_empty() else Array(firms)):
		if DB.companies.has(company):
			_long(company, 3 if firms.is_empty() else 5)
	print("OK boatos" if bad == 0 else "FALHOU %d" % bad)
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


## Dias sem ninguém mexer: conflitos aparecem com parcimônia e nada trava.
func _long(company: String, days: int) -> void:
	_fresh(company, 77)
	var fights := [0, 0]
	s.brawls.finished.connect(func(r: Dictionary) -> void:
		fights[0] += 1
		fights[1] += int(r.socos > 0))
	var told := 0
	for d in days:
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
	print("%s em %d dias: %d conflitos (%d com soco), %d fofocas em %d conversas, %d assuntos" % [company, days, fights[0], fights[1], told, s.social.completed, s.rumors.list.size()])
	check(fights[0] <= days * 2 and fights[1] <= days, company + ": conflito é exceção, não rotina")
	check(told >= days and told < s.social.completed * 0.6, company + ": fofoca é parte da conversa")
	for r: Dictionary in s.rumors.list:
		if verbose:
			print("   ", r.tipo, " ", s.rumors._name(r.sobre), " ", s.rumors._name(r.com), " ", roundi(s.rumors.reach(r) * 100), "%")
