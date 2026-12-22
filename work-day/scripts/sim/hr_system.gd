class_name HrSystem
extends RefCounted
## RH da empresa: folha de pagamento, vagas, candidatos, entrevista, proposta, contratação e
## demissão. Regras em data/rh.json; candidatos saem do mesmo gerador do elenco (StaffGen).
## Lógica pura sobre o OfficeSim, testável headless.
##
## Ganchos para a IA dos NPCs (conversa procedural):
##   interview_provider: Callable(candidate: Dictionary, ask: Dictionary) -> Dictionary
##       ask = {perguntas: Array[String], tom: String}. Devolve o mesmo formato de interview():
##       {falas: [[quem, texto], ...], impressao: float (-1..1), revelado: {chave: valor}, queixa: bool}
##   dismissal_provider: Callable(e: Employee, justa_causa: bool) -> Dictionary
##       Conversa da demissão; pode devolver {falas: [...], reacao: String}. O custo e a saída da
##       pessoa continuam aqui (sim._fire), para o dinheiro e a folha ficarem num lugar só.
## Sem provider, vale o roteiro padrão de data/rh.json.

signal vacancy_opened(v: Dictionary)
signal candidate_arrived(c: Dictionary)
signal interview_done(c: Dictionary, result: Dictionary)
signal hired(e: Employee)
signal dismissed(id: String, cost: float)

const DATA_PATH := "res://data/rh.json"

# O próprio OfficeSim é dono do RH, inclusive em simulação sem tela.
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref() if _office != null else null
var rules: Dictionary = {}
var vacancies: Array = []            # {id, cargo (dict), mesa, salario, dia, aberta}
var candidates: Dictionary = {}      # id -> {id, vaga, dados, pretensao, status, chega_dia, impressao, revelado, falas, salario, comeca_dia}
var admissions: Dictionary = {}      # id do funcionário -> dia de entrada
var rng := RandomNumberGenerator.new()
var interview_provider := Callable()
var dismissal_provider := Callable()
var _next := 1


func setup(s: OfficeSim) -> void:
	_office = weakref(s)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	rules = d if d is Dictionary else {}
	rng.seed = hash("rh:" + str(sim.company.get("id", ""))) + sim.day


# ------------------------------------------------------------------ folha

func payroll() -> Dictionary:
	var rows: Array = []
	var total := 0.0
	for e: Employee in sim.active_staff():
		rows.append({"id": e.id, "nome": e.nome, "cargo": e.cargo, "salario": e.salario, "mesa": e.mesa,
			"desde": int(admissions.get(e.id, 0))})
		total += e.salario
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["salario"]) > float(b["salario"]))
	var month_days := float((DB.cfg("tempo", {}) as Dictionary).get("dias_no_mes", 22))
	return {"linhas": rows, "total_mes": total, "por_dia": total / month_days, "pessoas": rows.size()}


func rescission_estimate(e: Employee, justa_causa: bool) -> Dictionary:
	## Mesma conta para a ficha, RH, demissão conversada e eventos.
	var r: Dictionary = rules.get("rescisao", {})
	var since := int(admissions.get(e.id, -1))
	var months := float(r.get("meses_padrao", 14)) if since < 0 else maxf(1.0, (sim.day - since) / 22.0)
	var s := e.salario
	var out := {"saldo": s * 0.5, "ferias": s * (months / 12.0) * (4.0 / 3.0) * 0.5}
	if not justa_causa:
		out["aviso_previo"] = s * (float(r.get("aviso_previo", 1.0)) + float(r.get("aviso_por_ano", 0.1)) * floorf(months / 12.0))
		out["decimo_terceiro"] = s * fmod(months, 12.0) / 12.0
		out["multa_fgts"] = s * float(r.get("fgts_mes", 0.08)) * months * float(r.get("multa_fgts", 0.4))
	var t := 0.0
	for k: String in out:
		out[k] = roundf(float(out[k]))
		t += out[k]
	out["total"] = t
	return out


# ------------------------------------------------------------------ vagas

func cargos() -> Array:
	return sim.company.get("cargos", [])


func free_desks() -> Array:
	var used: Array = []
	for e: Employee in sim.active_staff():
		used.append(e.mesa)
	for v: Dictionary in vacancies:
		if v["aberta"]:
			used.append(v["mesa"])
	for c: Dictionary in candidates.values():
		if c["status"] == "contratado":
			used.append(str(c["dados"].get("mesa", "")))
	return NpcStore.free_desks(sim.layout, used)


func open_vacancy(cargo_id: String, offer := 0.0) -> Dictionary:
	if not Campanha.role.can("abrir_vaga"):
		return {"why": "Você não pode anunciar vagas."}
	var cost := float(rules.get("anuncio_custo", 0))
	if sim.money < cost:
		return {"why": "Caixa insuficiente para pagar o anúncio."}
	if offer != 0.0 and not valid_salary(offer):
		return {"why": "Salário fora da faixa da empresa."}
	var cargo: Dictionary = {}
	for c: Dictionary in cargos():
		if str(c.get("id", "")) == cargo_id:
			cargo = c
	if cargo.is_empty():
		return {"why": "esse cargo não existe nesta empresa"}
	var desks := free_desks()
	if desks.is_empty():
		return {"why": "não tem mesa livre: demita alguém ou espere alguém sair"}
	var sal_r: Array = cargo.get("salario", [3000, 6000])
	var sal := offer if offer > 0.0 else (float(sal_r[0]) + float(sal_r[1])) * 0.5
	var v := {"id": "vaga_%d" % _next, "cargo": cargo, "mesa": desks[0], "salario": roundf(sal / 50.0) * 50.0,
		"dia": sim.day, "aberta": true}
	_next += 1
	vacancies.append(v)
	sim.money -= cost
	sim.report["custos"] = float(sim.report.get("custos", 0.0)) + cost
	var n_r: Array = rules.get("candidatos_por_vaga", [2, 4])
	var d_r: Array = rules.get("dias_para_chegar", [0, 2])
	for i in rng.randi_range(int(n_r[0]), int(n_r[1])):
		var c := _make_candidate(v)
		c["chega_dia"] = sim.day + (int(d_r[0]) if i == 0 else rng.randi_range(int(d_r[0]), int(d_r[1])))
		c["status"] = "a_caminho"
		candidates[c["id"]] = c
	sim._feed("Vaga aberta: %s (R$ %s). O anúncio custou R$ %s." % [cargo.get("nome", ""), OfficeSim._money(v["salario"]), OfficeSim._money(cost)], "info", "")
	vacancy_opened.emit(v)
	arrivals()
	return v


func close_vacancy(vaga_id: String) -> void:
	if not Campanha.role.can("abrir_vaga"):
		return
	for v: Dictionary in vacancies:
		if v["id"] == vaga_id:
			v["aberta"] = false
	for c: Dictionary in candidates.values():
		if c["vaga"] == vaga_id and c["status"] in ["a_caminho", "aguardando", "entrevistado"]:
			c["status"] = "dispensado"


func decline(cand_id: String) -> void:
	var c: Dictionary = candidates.get(cand_id, {})
	if not c.is_empty() and Campanha.role.can("entrevistar") and c["status"] in ["aguardando", "entrevistado"]:
		c["status"] = "dispensado"
		_close_if_empty(c["vaga"])


func _close_if_empty(vaga_id: String) -> void:
	for c: Dictionary in candidates.values():
		if c["vaga"] == vaga_id and c["status"] in ["a_caminho", "aguardando", "entrevistado"]:
			return
	close_vacancy(vaga_id)


func _make_candidate(v: Dictionary) -> Dictionary:
	var gen := StaffGen.new()
	gen.rng.seed = rng.randi()
	var comp := sim.company.duplicate()
	var cg: Dictionary = (v["cargo"] as Dictionary).duplicate()
	cg["peso"] = 1
	comp["cargos"] = [cg]
	var existing: Array = []
	for e: Employee in sim.staff:
		existing.append(e)
	for c: Dictionary in candidates.values():
		existing.append(c["dados"])
	var d: Dictionary = gen.generate(comp, 1, [v["mesa"]], existing)[0]
	var base := float(d.get("salario", v["salario"]))
	var p_r: Array = rules.get("pretensao", [0.9, 1.35])
	var id := "cand_%d" % _next
	_next += 1
	d["id"] = "%s_c%d" % [str(d["id"]).split("_")[0], _next]
	return {"id": id, "vaga": v["id"], "dados": d, "pretensao": roundf(base * rng.randf_range(float(p_r[0]), float(p_r[1])) / 50.0) * 50.0,
		"status": "a_caminho", "chega_dia": sim.day, "impressao": 0.0, "revelado": {}, "falas": [], "salario": 0.0, "comeca_dia": -1,
		"anuncio": v["salario"], "perguntas": [], "desespero": rng.randf()}


func arrivals() -> Array:
	## Candidatos que chegaram hoje e esperam a entrevista (na recepção).
	var out: Array = []
	for c: Dictionary in candidates.values():
		if c["status"] == "a_caminho" and int(c["chega_dia"]) <= sim.day:
			c["status"] = "aguardando"
			out.append(c)
			candidate_arrived.emit(c)
	if not out.is_empty():
		sim._feed("%d candidato(s) esperando entrevista na recepção." % out.size(), "info", "")
	return out


func waiting() -> Array:
	return candidates.values().filter(func(c: Dictionary) -> bool: return c["status"] in ["aguardando", "entrevistado"])


func interview_room() -> String:
	## Sala onde as entrevistas acontecem: a primeira de rh.json que existir na planta.
	for nome: Variant in rules.get("sala_entrevista", []):
		for letter: String in sim.layout.rooms:
			if str((sim.layout.rooms[letter] as Dictionary).get("nome", "")) == str(nome):
				return letter
	return sim.layout.room_at(sim.layout.entrance_in)


# ------------------------------------------------------------------ entrevista

func questions() -> Array:
	return rules.get("perguntas", [])


func tones() -> Array:
	return rules.get("tons", [])


func interview(cand_id: String, asked: Array, tone := "cordial") -> Dictionary:
	var c: Dictionary = candidates.get(cand_id, {})
	if c.is_empty() or not c["status"] in ["aguardando", "entrevistado"]:
		return {"why": "esse candidato não está esperando entrevista"}
	if not Campanha.role.can("entrevistar"):
		return {"why": "Você não pode entrevistar candidatos."}
	var done: Array = c.get("perguntas", [])
	var chosen: Array = []
	for q: Dictionary in questions():
		if q.id in asked and not q.id in done:
			chosen.append(q.id)
	if chosen.is_empty() or chosen.size() > int(rules["perguntas_por_rodada"]):
		return {"why": "Escolha de uma a três perguntas novas."}
	if not tones().any(func(t: Dictionary) -> bool: return t.id == tone):
		return {"why": "Escolha um tom de voz."}
	asked = chosen
	var res: Dictionary
	if interview_provider.is_valid():
		res = interview_provider.call(c, {"perguntas": asked, "tom": tone})
	else:
		res = _default_interview(c, asked, tone)
	c["perguntas"] = done + chosen
	c["status"] = "entrevistado"
	c["impressao"] = clampf(float(c["impressao"]) + float(res.get("impressao", 0.0)), -1.0, 1.0)
	(c["revelado"] as Dictionary).merge(res.get("revelado", {}), true)
	(c["falas"] as Array).append_array(res.get("falas", []))
	if bool(res.get("queixa", false)):
		sim.reputacao = clampf(sim.reputacao - 4.0, 0.0, 100.0)
		sim.estilo = clampf(sim.estilo - 3.0, -100.0, 100.0)
		sim._feed("%s saiu da entrevista constrangido(a) e falou mal da empresa por aí." % c["dados"]["apelido"], "ruim", "")
		if float(c["impressao"]) < -0.5:
			c["status"] = "recusou"
			_close_if_empty(c["vaga"])
	interview_done.emit(c, res)
	return res


func _default_interview(c: Dictionary, asked: Array, tone: String) -> Dictionary:
	var d: Dictionary = c["dados"]
	var tr: Dictionary = d.get("tracos", {})
	var falas: Array = []
	var rev := {}
	var imp := 0.0
	var complain := 0.0
	var guest := sim.ai.interview(d)
	guest.asking = int(c["pretensao"])
	for t: Dictionary in tones():
		if t["id"] == tone:
			# A primeira impressão positiva não se repete ao fatiar a entrevista.
			imp += minf(0.0, float(t.impressao)) if c.status == "entrevistado" else float(t.impressao)
			complain = maxf(complain, float(t.get("queixa_chance", 0.0)))
	for q: Dictionary in questions():
		if not q["id"] in asked:
			continue
		var ans: Array = q.get("respostas", ["..."])
		var key := str(q.get("revela", ""))
		var level := 0.5
		match key:
			"habilidade":
				level = float(d.get("habilidade", 0.5))
				rev["habilidade"] = int(round(level * 100.0 / 10.0) * 10.0)
			"pretensao":
				rev["pretensao"] = c["pretensao"]
			"vida":
				rev["estado_civil"] = str((d.get("vida", {}) as Dictionary).get("estado_civil", "?"))
			_:
				level = float(tr.get(key, 0.5))
				rev[key] = "baixo" if level < 0.38 else ("alto" if level > 0.62 else "médio")
		var i := clampi(int(level * ans.size()), 0, ans.size() - 1)
		falas.append(["você", str(q["texto"])])
		var line := str(ans[i]).replace("{pretensao}", OfficeSim._money(c["pretensao"]))
		if q.get("dialogo", false):
			var reply := guest.ask(str(q.texto))
			if not str(reply.fala).is_empty():
				line = reply.fala
			if reply.get("consequencia") == "ent_exagera":
				rev["habilidade"] = mini(100, int(rev.get("habilidade", 0)) + 20)
				c["exagerou"] = true
			rev.merge(guest.revealed, true)
		falas.append([str(d["apelido"]), line])
		imp += float(q.get("impressao", 0.0))
		complain = maxf(complain, float(q.get("queixa_chance", 0.0)))
	return {"falas": falas, "impressao": imp, "revelado": rev, "queixa": rng.randf() < complain}


# ------------------------------------------------------------------ proposta e contratação

func valid_salary(salary: float) -> bool:
	return is_finite(salary) and salary >= float(rules.salario_minimo) and salary <= float(rules.salario_maximo)


func accept_chance(cand_id: String, salary: float) -> float:
	var c: Dictionary = candidates.get(cand_id, {})
	if c.is_empty() or not valid_salary(salary):
		return 0.0
	return sim.formula(str(rules.get("aceita_formula", "0.5")), {"oferta": salary, "pretensao": maxf(1.0, float(c["pretensao"])),
		"reputacao": sim.reputacao, "estilo": sim.estilo, "impressao": float(c["impressao"]), "desespero": float(c.get("desespero", 0.5))})


func offer(cand_id: String, salary: float) -> Dictionary:
	var c: Dictionary = candidates.get(cand_id, {})
	if c.is_empty() or not c["status"] in ["aguardando", "entrevistado"]:
		return {"aceitou": false, "motivo": "esse candidato não está mais no processo"}
	if not Campanha.role.can("contratar") or not valid_salary(salary):
		return {"aceitou": false, "motivo": "proposta inválida"}
	if not vacancies.any(func(v: Dictionary) -> bool: return v.id == c.vaga and v.aberta):
		return {"aceitou": false, "motivo": "a vaga já foi fechada"}
	var ch := accept_chance(cand_id, salary)
	if ch <= 0.0 or (ch < 1.0 and rng.randf() >= ch):
		c["status"] = "recusou"
		_close_if_empty(c.vaga)
		var why := "achou pouco" if salary < float(c["pretensao"]) else "não gostou do clima da entrevista"
		sim._feed("%s recusou a proposta (%s)." % [c["dados"]["apelido"], why], "ruim", "")
		return {"aceitou": false, "motivo": why, "chance": ch}
	c["status"] = "contratado"
	c["salario"] = salary
	c["comeca_dia"] = sim.day + int(rules.get("dias_ate_comecar", 1))
	for v: Dictionary in vacancies:
		if v["id"] == c["vaga"]:
			v["aberta"] = false
			c["dados"]["mesa"] = v["mesa"]
	for o: Dictionary in candidates.values():
		if o["vaga"] == c["vaga"] and o != c and o["status"] in ["a_caminho", "aguardando", "entrevistado"]:
			o["status"] = "dispensado"
	sim._feed("%s aceitou! Começa no dia %d, com salário de R$ %s." % [c["dados"]["apelido"], c["comeca_dia"], OfficeSim._money(salary)], "bom", "")
	return {"aceitou": true, "motivo": "", "chance": ch, "comeca_dia": c["comeca_dia"]}


func new_day() -> Array:
	## Chamar logo depois de OfficeSim.next_day(): quem foi contratado entra, candidatos chegam.
	var out: Array = []
	for c: Dictionary in candidates.values():
		if c["status"] == "contratado" and int(c["comeca_dia"]) <= sim.day:
			var desk := str(c.dados.mesa)
			if sim.active_staff().any(func(e: Employee) -> bool: return e.mesa == desk):
				var free := free_desks()
				if free.is_empty():
					sim._feed("%s aguarda uma mesa livre para começar." % c.dados.apelido, "ruim", "")
					continue
				c.dados.mesa = free[0]
			out.append(_hire(c))
	arrivals()
	return out


func _hire(c: Dictionary) -> Employee:
	var d: Dictionary = (c["dados"] as Dictionary).duplicate(true)
	d["salario"] = c["salario"]
	var base_id := str(d["id"])
	var id := base_id
	var n := 2
	while sim.by_id.has(id):
		id = "%s_%d" % [base_id, n]
		n += 1
	d["id"] = id
	var e := Employee.from_data(d, sim.rng)
	e.status = "casa"
	e.pos = sim.layout.entrance
	e.add("simpatia", float(c.impressao) * 20.0)
	e.add("estresse", 8.0)
	e.add("satisfacao", clampf((float(c.salario) / maxf(1.0, float(c.pretensao)) - 1.0) * 30.0, -12.0, 12.0))
	# primeiro dia: chega no horário, um pouco nervoso
	var t: Dictionary = DB.cfg("tempo", {})
	e.chegada_h = float(t.get("inicio", 9.0)) - 0.3
	e.saida_h = float(t.get("fim", 18.0))
	sim.social.feelings.introduce(e, sim.staff)
	sim._add(e)
	admissions[e.id] = sim.day
	c["status"] = "empregado"
	c["funcionario"] = e.id
	e.lembrar(sim.day, "Primeiro dia na empresa.")
	sim._feed("%s começou hoje como %s." % [e.apelido, e.cargo], "bom", e.id)
	hired.emit(e)
	return e


# ------------------------------------------------------------------ demissão

func dismiss(id: String, justa_causa := false, style := "apoio") -> Dictionary:
	var e: Employee = sim.by_id.get(id)
	if e == null or e.gone():
		return {"why": "Essa pessoa não trabalha mais aqui."}
	if not Campanha.role.can("demitir"):
		return {"why": "Você não pode demitir funcionários."}
	if justa_causa and not has_cause(e):
		return {"why": "Justa causa exige confissão, agressão ou três advertências em 30 dias."}
	var talk := {}
	if dismissal_provider.is_valid():
		talk = dismissal_provider.call(e, justa_causa)
	else:
		var line := ""
		for notice: Dictionary in rules.comunicados:
			if notice.id == ("direto" if justa_causa else style):
				line = e.g(notice.fala)
		if line.is_empty():
			return {"why": "Escolha como comunicar a saída."}
		var reply := sim.ai.dialogue.talk(e, line, "chefe", {"tema": "demissao"})
		talk = {"falas": [["você", line], [e.apelido, reply.fala]], "reacao": reply.ato,
			"processo": reply.consequencia == "demite_processo"}
		sim._say(e, reply.fala)
		e.lembrar(sim.day, line)
	var est := rescission_estimate(e, justa_causa)
	sim.ai._do_fire(e, bool(talk.get("processo", false)), justa_causa)
	return {"custo": est.total, "estimativa": est, "conversa": talk, "processo": e.processo}


# ------------------------------------------------------------------ salvar

## O que sustenta uma justa causa: confissão, agressão registrada ou três advertências no mês.
func has_cause(e: Employee) -> bool:
	return not e.segredos_resolvidos.is_empty() or e.mente.get("justa_causa", "") != "" or warnings(e) >= 3 or sim.pcs.proofs(e) >= 3


## Advertência por escrito. A terceira em 30 dias sustenta uma justa causa.
func warn(e: Employee, why: String) -> int:
	var list: Array = e.mente.get("advertencias", [])
	list.append({"dia": sim.day, "motivo": why})
	e.mente.advertencias = list
	for k: Array in [["respeito", 3], ["medo", 7], ["simpatia", -7], ["estresse", 8], ["satisfacao", -4]]:
		e.add(k[0], k[1])
	e.lembrar(sim.day, "Recebeu advertência por %s." % why)
	sim._feed("%s recebeu advertência por %s. É a %dª." % [e.apelido, why, warnings(e)], "ruim", e.id)
	return warnings(e)


func warnings(e: Employee) -> int:
	return (e.mente.get("advertencias", []) as Array).filter(func(w: Dictionary) -> bool: return sim.day - int(w.dia) <= 30).size()


## Suspensão: vai para casa agora, não recebe pelos dias e volta com a cara fechada.
func suspend(e: Employee, days: int, why: String) -> void:
	e.mente.suspenso = why
	e.mente.return_day = sim.day + days + 1
	for k: Array in [["respeito", 2], ["medo", 9], ["simpatia", -12], ["satisfacao", -9]]:
		e.add(k[0], k[1])
	sim.money += e.salario / float(DB.cfg("tempo.dias_no_mes", 22)) * days
	e.lembrar(sim.day, "Foi suspenso(a) por %s." % why)
	sim._feed("%s foi para casa: suspensão até o dia %d por %s." % [e.apelido, int(e.mente.return_day), why], "ruim", e.id)
	if e.status == "presente":
		sim._release(e)
		e.sai_cedo = true
		sim._go_home(e)


func to_save() -> Dictionary:
	var roster := {}
	for e: Employee in sim.staff:
		# O elenco inicial continua no editor. Só as admissões precisam de uma ficha extra.
		roster[e.id] = {"saida": e.status if e.gone() else "", "salario": e.salario, "cargo": e.cargo}
		if e.status == "hospital":
			roster[e.id]["return_day"] = e.mente.return_day
		if admissions.has(e.id):
			roster[e.id]["ficha"] = e.to_data()
	return {"empresa": sim.company.id, "dia": sim.day, "caixa": sim.money,
		"ocorrencias": sim.response.to_save(),
		"custos": sim.report.custos, "saidas": sim.report.saidas.duplicate(),
		"vagas": vacancies.duplicate(true), "candidatos": candidates.duplicate(true),
		"admissoes": admissions.duplicate(), "equipe": roster, "proximo": _next,
		"rng": str(rng.state)}


func from_save(d: Dictionary) -> void:
	if str(d.get("empresa", sim.company.id)) != str(sim.company.id):
		return
	vacancies = d.get("vagas", []).duplicate(true)
	candidates = d.get("candidatos", {}).duplicate(true)
	admissions = d.get("admissoes", {}).duplicate()
	_next = int(d.get("proximo", 1))
	if not d.has("equipe"):
		return # formato anterior, só havia os processos seletivos
	rng.state = int(d.rng)
	sim.day = int(d.dia)
	sim.report.dia = sim.day
	sim.money = float(d.caixa)
	sim.report.custos = float(d.custos)
	sim.report.saidas = d.saidas.duplicate()
	if d.has("ocorrencias"):
		sim.response.from_save(d.ocorrencias)
	var roster: Dictionary = d.equipe
	# Restaura sem uma nova cobrança ou uma nova reação de quem ficou.
	for e: Employee in sim.active_staff():
		var status := str(roster.get(e.id, {}).get("saida", "demissionario"))
		if status != "":
			sim._release(e)
			e.status = status
			e.moving = false
			e.ocupado_chefe = false
			e.slot = {}
			sim.staff_left.emit(e.id)
	for id: String in roster:
		var row: Dictionary = roster[id]
		if row.saida != "":
			continue
		var e: Employee = sim.by_id.get(id)
		var needs_arrival := e == null or e.gone()
		if e == null:
			if not row.has("ficha"):
				continue
			e = Employee.from_data(row.ficha, sim.rng)
			sim._add(e)
		e.salario = float(row.salario)
		e.cargo = str(row.cargo)
		if needs_arrival:
			e.status = "casa"
			e.moving = false
			e.pos = sim.layout.entrance
			e.chegada_h = float(DB.cfg("tempo.inicio", 9.0)) - 0.3
			e.saida_h = float(DB.cfg("tempo.fim", 18.0))
			hired.emit(e)
		if int(row.get("return_day", 0)) > sim.day:
			sim._release(e)
			e.slot = {}
			e.mente.return_day = int(row.return_day)
			e.status = "hospital"
			e.moving = false
			e.ocupado_chefe = false
		elif e.status == "hospital":
			e.mente.erase("return_day")
			e.status = "casa"
