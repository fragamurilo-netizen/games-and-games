extends SceneTree
## Memória do mundo: cidade, academia, ex-atleta e liga guardam o que a casa fez, e isso muda a torcida, a luta, a procura por
## adversário e a mesa de negociação. Confere também o tamanho, o esquecimento e o save.
##   godot --headless --path . --script res://tools/memoria_probe.gd
var _fail := 0


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _ok(what: String, yes: bool, more := "") -> void:
	print("%s %s%s" % ["ok  " if yes else "FALHA", what, "  (%s)" % more if more != "" else ""])
	_fail += int(not yes)


func _pair(w: GameWorld, ev: FightEvent, mine: bool, local_opp: bool) -> Array:
	for f: Fighter in w.fighters.values():
		if not f.is_pro() or f.retired or f.bout_id >= 0 or f.nation == ev.nation or not f.injury.is_empty() or f.team_id < 0 or Leagues.signed(f) or Persona.has(f, "frio"):
			continue
		for o: Fighter in w.in_division(f.division):
			if o.id != f.id and o.bout_id < 0 and not o.retired and o.is_pro() and (o.nation == ev.nation) == local_opp and o.team_id >= 0 and o.team_id != f.team_id and w.team(o.team_id).kind == "academia" and absf(o.level() - f.level()) < 6.0 and Matchmaker.can_face(w, f, o):
				if mine:
					f.team_id = w.user_team_id
					f.contract = {"cut": 0.2, "fights": 5}
				return [f, o]
	return []


func _fight(w: GameWorld, ev: FightEvent, f: Fighter, o: Fighter, win: bool) -> Bout:
	var b := Matchmaker.make_bout(w, ev, f, o, false, true)
	b.status = "marcada"
	var e := Career.engine_for(w, b, false)
	var r := e.run_all()
	r["winner"] = 0 if win == (b.a == f.id) else 1
	r["method"] = "KO"
	r["round"] = 2
	Career.resolve(w, b, r, e)
	return b


func _run() -> void:
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color.RED, Color.BLACK, 250000.0, 2027)
	var ev: FightEvent = null
	for x: FightEvent in w.events.values():
		if not x.done and x.city != "" and x.nation != "BRA" and x.week > w.week and x.week < w.week + 12 and x.kind == "" and (ev == null or x.tier > ev.tier):
			ev = x
	_ok("há noite marcada fora do país", ev != null)
	var p := _pair(w, ev, true, true)
	_ok("há luta contra alguém da terra", not p.is_empty())
	var f: Fighter = p[0]
	var o: Fighter = p[1]
	var before := Memoria.torcida(w, ev, f, o)
	var b := _fight(w, ev, f, o, true)
	var c := Memoria.cidade(w, ev.city, ev.nation)
	_ok("a cidade guardou a luta", int(c.get("n", 0)) == 1 and int(c.v) == 1 and (c.ult as Array).size() == 1)
	_ok("quem vence o herói da casa sai vaiado", float(c.a) < -7.0 and Memoria.torcida(w, ev, f, o) < before, "%.1f" % float(c.a))
	_ok("o mapa conta", Memoria.frase_cidade(w, "%s|%s" % [ev.city, ev.nation]) != "", Memoria.frase_cidade(w, "%s|%s" % [ev.city, ev.nation]))
	_ok("a academia guardou mágoa", float(Memoria.academia(w, o.team_id).get("m", 0.0)) >= Memoria.MAGOA, str(Memoria.academia(w, o.team_id)))
	var mate: Fighter = null
	for x: Fighter in w.team_fighters(o.team_id):
		if x.id != o.id:
			mate = x
	_ok("o colega dele quer o troco", mate != null and Memoria.conta(w, mate) > 0.0 and Memoria.quer(w, mate) > 0.0)
	if mate != null:
		print("     ", Memoria.laco(w, f, mate, ev), " / ", Memoria.frase_academia(w, o.team_id))
	# A vaia entra no motor só do lado certo.
	f.bout_id = -1
	o.bout_id = -1
	var b2 := Matchmaker.make_bout(w, ev, f, o, false, false)
	Memoria._abre(w, ev.city, ev.nation).a = -60.0
	var m := Memoria.mods(w, b2)
	var side := 0 if b2.a == f.id else 1
	_ok("vaia tira cabeça e fôlego, a terra empurra o rival", float(m[side].get("qi", 0.0)) < 0.0 or Persona.has(f, "falastrao") or Persona.has(f, "showman") or Persona.has(f, "encrenqueiro"), str(m))
	_ok("nada disso passa de sete pontos", m.all(func(d: Dictionary) -> bool: return d.values().all(func(v: float) -> bool: return absf(v) <= 7.0)), str(m))
	# Ex-atleta.
	b2.status = "cancelada"
	f.bout_id = -1
	o.bout_id = -1
	Signing.release(w, f)
	_ok("quem foi dispensado tem conta a acertar", Memoria.conta(w, f) == 1.0)
	print("     ", Memoria.laco(w, mate if mate != null else o, f, ev))
	# A liga.
	for i in 6:
		Memoria.recusou(w, {"event": ev.id})
	_ok("recusar demais pesa na mesa", not Memoria.mesa(w, ev).is_empty() and float(Memoria.mesa(w, ev)[1]) < 0.0, str(Memoria.mesa(w, ev)))
	# Save: as chaves voltam como texto e a leitura é a mesma.
	var again := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	RealWorld.sync(again)
	_ok("o save guarda tudo", JSON.stringify(again.site["mem"]) == JSON.stringify(JSON.parse_string(JSON.stringify(w.site["mem"]))))
	_ok("e lê igual", Memoria.conta(again, again.fighter(f.id)) == 1.0 and Memoria.mesa(again, again.event(ev.id)) == Memoria.mesa(w, ev))
	# Um save antigo não tem nada disso.
	again.site.erase("mem")
	_ok("save antigo abre sem memória", Memoria.cidades(again).is_empty() and Memoria.conta(again, again.fighter(f.id)) == 0.0 and not again.site.has("mem"))
	Memoria.semana(again)
	_ok("e a semana não cria nada à toa", not again.site.has("mem"))
	# O tempo apaga, e o livro não cresce sem fim.
	for i in 120:
		Memoria._abre(w, "Cidade %d" % i, "BRA").last = i
	Memoria.semana(w)
	_ok("no máximo %d cidades" % Memoria.CIDADES, Memoria.cidades(w).size() <= Memoria.CIDADES)
	var a0 := absf(float(Memoria.cidade(w, ev.city, ev.nation).get("a", 0.0)))
	for i in 110:
		w.week += 1
		Memoria.semana(w)
	_ok("dois anos depois a vaia virou murmúrio", absf(float(Memoria.cidade(w, ev.city, ev.nation).get("a", 0.0))) < a0 * 0.4 or Memoria.cidade(w, ev.city, ev.nation).is_empty())
	_ok("e o ex-atleta já seguiu a vida", Memoria.conta(w, f) == 0.0 or f.team_id >= 0)
	print("FALHAS %d" % _fail)
	quit(1 if _fail > 0 else 0)
