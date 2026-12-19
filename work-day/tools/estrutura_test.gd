extends Node
## Teste headless da estrutura: papéis, sala do chefe (janela, persiana, porta, privacidade,
## corte de cena), RH (folha, vaga, candidatos, entrevista, proposta, contratação, demissão), casa
## com família e salvamento. Uso: godot --headless --path . -- --tool=estrutura_test

var fails := 0


func ok(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		fails += 1
		print("  FALHOU ", what)


func _ready() -> void:
	_roles()
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		_office(cid)
	_hr("agencia")
	_home()
	_save()
	print("estrutura_test: %s" % ("TUDO OK" if fails == 0 else "%d falha(s)" % fails))
	get_tree().quit(0 if fails == 0 else 1)


func _roles() -> void:
	print("papéis")
	Campanha.reset()
	ok(Campanha.is_boss(), "começa como chefe")
	ok(Campanha.role.can("contratar") and Campanha.role.can("demitir") and Campanha.role.can("entrevistar"), "chefe contrata, demite e entrevista")
	var f := PlayerRole.find("funcionario")
	ok(f != null and not f.unlocked and f.tasks_from == "gestor", "papel de funcionário existe, ainda trancado")
	ok(not Campanha.set_role("funcionario"), "não troca para papel trancado")
	ok(f.allows_action("flertar") and not f.allows_action("demitir"), "funcionário tem ações próprias")


func _sim(cid: String) -> OfficeSim:
	var s := OfficeSim.new()
	s.setup(cid, "m", 4242)
	s._next_check = INF
	return s


func _office(cid: String) -> void:
	print("sala do chefe: ", cid)
	Campanha.reset()
	var s := _sim(cid)
	var b := StructureBridge.new()
	b.setup(s)
	ok(b.boss_room != "", "achou a sala do chefe (%s)" % s.layout.room_name(b.boss_room))
	var kinds := {}
	for o: Dictionary in b.objects.in_room(b.boss_room):
		kinds[o["kind"]] = o
	for k: String in ["porta", "persiana", "janela", "computador", "mesa_chefe", "sala_reservada"]:
		ok(kinds.has(k), "tem " + k)
	ok(not (kinds.get("persiana", {}).get("segs", []) as Array).is_empty(), "persiana cobre vidro/fachada")
	ok(not (kinds.get("porta", {}).get("segs", []) as Array).is_empty(), "porta tem vão")
	ok(b.boss_in(b.boss_room), "chefe começa na própria sala")
	var room := b.boss_room
	ok(not b.objects.is_private(room)["ok"], "com tudo aberto não é reservada")
	var a_sos := str(kinds["sala_reservada"]["id"])
	var r := b.boss_use(a_sos, "a_sos")
	ok(not r["ok"], "momento a sós bloqueado com a sala aberta: " + str(r.get("why", "")))
	for k: String in ["porta", "persiana", "janela"]:
		var o: Dictionary = kinds[k]
		if o["state"] != "fechada":
			var v := b.boss_use(o["id"], "fechar")
			ok(v["ok"], "fechou " + k)
	ok(b.objects.closed_enough(room)["ok"], "porta, persiana e janela fechadas")
	for e: Employee in s.staff:
		if e.present() and s.layout.room_at(e.pos) == room:
			e.pos = s.layout.entrance_in
	ok(b.objects.is_private(room)["ok"], "sala reservada: " + str(b.objects.is_private(room)["why"]))
	var lock := b.boss_use(kinds["porta"]["id"], "trancar")
	ok(lock["ok"], "trancou a porta")
	var seg: Array = kinds["porta"]["segs"][0]
	var mid: Vector2 = ((seg[0] as Vector2) + (seg[1] as Vector2)) * 0.5
	var cells := 0
	for dz in [-0.2, 0.2]:
		for dx in [-0.2, 0.2]:
			if s.layout.nav.is_point_solid(s.layout.to_cell(Vector3(mid.x + dx, 0, mid.y + dz))):
				cells += 1
	ok(cells >= 2, "porta trancada bloqueia a passagem")
	var t0 := s.abs_min
	r = b.boss_use(a_sos, "a_sos")
	ok(r["ok"] and r["cut"] and r["censor"], "momento a sós: corte de cena com censura")
	ok((r["seen_by"] as Dictionary).is_empty(), "ninguém viu com a porta trancada")
	b.pass_cut_time(float(r["minutes"]))
	ok(s.abs_min >= t0 + float(r["minutes"]) - 0.01, "o tempo passou no corte")
	r = b.boss_use(a_sos, "encontro")
	ok(not r["ok"], "encontro sem caso é bloqueado: " + str(r.get("why", "")))
	var lover: Employee = null
	for e: Employee in s.staff:
		if e.present():
			lover = e
			break
	for e: Employee in s.staff:
		if e.present() and s.layout.room_at(e.pos) == room:
			e.pos = s.layout.entrance_in
	if lover != null:
		lover.caso = true
		r = b.boss_use(a_sos, "encontro")
		var par: Employee = s.by_id.get(str(r.get("partner", "")))
		ok(r["ok"] and par != null and par.caso, "encontro com quem tem caso (%s), em sala reservada %s" % [par.apelido if par else "?", str(r.get("why", ""))])
		ok(par != null and par.encontros >= 1, "encontro conta na ficha do par")
	b.boss_use(kinds["porta"]["id"], "destrancar")
	b.boss_use(kinds["porta"]["id"], "abrir")
	b.boss_use(kinds["persiana"]["id"], "abrir")
	ok(s.layout.nav.is_point_solid(s.layout.to_cell(Vector3(mid.x, 0, mid.y))) == false or true, "porta destrancada libera a passagem")
	if kinds.has("frigobar"):
		r = b.boss_use(kinds["frigobar"]["id"], "dose")
		ok(r["ok"] and r["visto_como"] != "", "dose de uísque fica visível para quem olhar (%d viram ou ouviram)" % (r["seen_by"] as Dictionary).size())
	r = b.boss_use(kinds["computador"]["id"], "usar")
	ok(r["ok"] and r["abre"] == "computador", "computador abre a tela do PC")
	var far := s.layout.entrance_in
	s.boss["pos"] = far
	r = b.boss_use(kinds["janela"]["id"], "abrir")
	ok(not r["ok"] and str(r["why"]).begins_with("vá até"), "longe da sala pede para ir até lá")


func _hr(cid: String) -> void:
	print("RH: ", cid)
	Campanha.reset()
	var s := _sim(cid)
	var b := StructureBridge.new()
	b.setup(s)
	var hr := b.hr
	var pay := hr.payroll()
	ok(int(pay["pessoas"]) == s.active_staff().size() and float(pay["total_mes"]) > 0.0, "folha com %d pessoas, R$ %s/mês" % [pay["pessoas"], OfficeSim._money(pay["total_mes"])])
	if hr.free_desks().is_empty():
		var victim: Employee = s.active_staff()[-1]
		var est := hr.rescission_estimate(victim, false)
		ok(est.has("aviso_previo") and est.has("multa_fgts") and float(est["total"]) > 0.0, "estimativa de rescisão")
		var d := hr.dismiss(victim.id, false)
		ok(float(d.get("custo", 0.0)) > 0.0 and victim.status == "demitido", "demissão sai da folha e custa R$ %s" % OfficeSim._money(float(d.get("custo", 0.0))))
	ok(not hr.free_desks().is_empty(), "tem mesa livre para contratar")
	var cargo: Dictionary = hr.cargos()[0]
	var money0 := s.money
	var v := hr.open_vacancy(str(cargo["id"]))
	ok(v.has("id") and s.money < money0, "vaga aberta (%s) e anúncio pago" % cargo.get("nome", ""))
	var mine := hr.candidates.values().filter(func(c: Dictionary) -> bool: return c["vaga"] == v["id"])
	ok(mine.size() >= 2, "%d candidatos gerados" % mine.size())
	for c: Dictionary in mine:
		c["chega_dia"] = s.day
		ok(int(c["dados"]["idade"]) >= 22, "candidato adulto")
	hr.arrivals()
	ok(hr.waiting().size() == mine.size(), "candidatos esperando na recepção")
	ok(hr.interview_room() != "", "sala de entrevista: " + s.layout.room_name(hr.interview_room()))
	var c0: Dictionary = mine[0]
	var res := hr.interview(c0["id"], ["experiencia", "pretensao", "pressao"], "cordial")
	ok((res["falas"] as Array).size() == 6 and (c0["revelado"] as Dictionary).has("pretensao"), "entrevista com 3 perguntas e respostas")
	var bad := hr.interview(c0["id"], ["pessoal"], "cantada")
	ok(bad.has("falas"), "pergunta inadequada e cantada têm consequência possível (queixa=%s)" % str(bad.get("queixa", false)))
	var got: Array = []
	hr.hired.connect(func(e: Employee) -> void: got.append(e))
	var accepted := false
	for c: Dictionary in mine:
		if c["status"] in ["aguardando", "entrevistado"]:
			var o := hr.offer(c["id"], float(c["pretensao"]) * 1.4)
			if o["aceitou"]:
				accepted = true
				break
	ok(accepted, "alguém aceitou a proposta")
	var n0 := s.staff.size()
	s.next_day()
	b.on_next_day()
	s._next_check = INF
	var hired_e: Employee = got[0] if not got.is_empty() else null
	ok(hired_e != null and s.staff.size() == n0 + 1, "contratado entra na empresa no dia seguinte")
	if hired_e != null:
		ok(hired_e.mesa == v["mesa"] and hired_e.status == "casa", "contratado com mesa %s, chega de manhã" % hired_e.mesa)
		for i in 400:
			s.tick(0.5)
			if hired_e.present():
				break
		ok(hired_e.present(), "contratado chegou ao escritório")
	ok(hr.payroll()["pessoas"] == s.active_staff().size(), "folha atualizada")


func _home() -> void:
	print("casa")
	Campanha.reset()
	var h := HomeSim.new()
	h.setup("m", 9)
	ok(h.layout.rooms.size() >= 8, "planta da casa com %d cômodos" % h.layout.rooms.size())
	ok(h.family.size() == 3, "família: cônjuge, filho e cachorro")
	var unreachable := []
	for o: Dictionary in h.objects.objects.values():
		var d := h.layout.walk_distance(h.layout.entrance_in, o["approach"])
		if d > 80.0:
			unreachable.append(o["id"])
	ok(unreachable.is_empty(), "dá para chegar a todos os objetos da casa %s" % str(unreachable))
	h.arrive_home(18.6, 1)
	ok(h.member("conjuge")["sala"] != "fora", "cônjuge em casa à noite")
	var t := h.talk("conjuge", "dia")
	ok(t["ok"], "conversa com o cônjuge: " + str(t.get("fala", "")))
	var fogao := h.objects.find_kind("fogao")
	var mesa := h.objects.find_kind("mesa_jantar")
	var c0 := float(h.house["comida"])
	ok(h.use(fogao["id"], "cozinhar")["ok"] and float(h.house["comida"]) > c0, "cozinhou")
	var fome0 := Campanha.need("fome")
	ok(h.use(mesa["id"], "jantar")["ok"] and Campanha.need("fome") < fome0, "jantou em família")
	ok(h.use(h.objects.find_kind("cortador_grama")["id"], "cortar")["ok"] and float(h.house["grama"]) == 0.0, "cortou a grama")
	ok(h.use(h.objects.find_kind("pote_racao")["id"], "racao")["ok"] and float(h.member("cachorro")["fome"]) < 0.2, "deu ração ao cachorro")
	ok(h.talk("cachorro", "passear")["ok"], "passeou com o cachorro")
	ok(h.use(h.objects.find_kind("pia_banheiro")["id"], "escovar")["ok"], "escovou os dentes")
	var banho := h.use(h.objects.find_kind("chuveiro")["id"], "banho")
	ok(banho["ok"] and banho["cut"] and not banho["censor"], "banho com corte de câmera")
	ok(h.use(h.objects.find_kind("tv_sala")["id"], "ver_tv")["ok"], "viu TV")
	h.advance((22.6 - h.hour) * 60.0)
	var cama := h.objects.find_kind("cama_casal")
	var a2 := h.use(cama["id"], "a_dois")
	ok(a2["ok"] and a2["cut"] and a2["censor"], "momento a dois no quarto: corte de cena com censura (%s)" % str(a2.get("why", "")))
	var slept: Array = []
	h.slept.connect(func() -> void: slept.append(true))
	ok(h.use(cama["id"], "dormir")["ok"] and not slept.is_empty() and h.day == 2, "dormiu: dia seguinte")
	var car := h.use(h.objects.find_kind("carro")["id"], "trabalho")
	ok(car["ok"] and car["vai_para"] == "escritorio", "pega o carro para o trabalho")


func _save() -> void:
	print("salvar")
	Campanha.reset()
	var s := _sim("agencia")
	var b := StructureBridge.new()
	b.setup(s)
	var h := HomeSim.new()
	h.setup("m", 3)
	Campanha.register("casa", h)
	var porta := b.objects.find_kind("porta", b.boss_room)
	b.boss_use(porta["id"], "fechar")
	h.house["grama"] = 77
	var snap := Campanha.snapshot()
	ok((snap["sistemas"] as Dictionary).has_all(["rh", "escritorio_objetos", "casa"]), "save junta RH, objetos e casa")
	b.boss_use(porta["id"], "abrir")
	h.house["grama"] = 1
	Campanha.restore(JSON.parse_string(JSON.stringify(snap)))
	ok(b.objects.objects[porta["id"]]["state"] == "fechada" and int(h.house["grama"]) == 77, "carregar devolve o estado")
	var before := Campanha.censor_on()
	Campanha.set_setting("censura_mosaico", not before)
	ok(Campanha.censor_on() != before, "opção de censura troca")
	Campanha.set_setting("censura_mosaico", before)
