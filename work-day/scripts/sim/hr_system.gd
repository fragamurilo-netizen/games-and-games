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

var sim: OfficeSim
var rules: Dictionary = {}
var vacancies: Array = []            # {id, cargo (dict), mesa, salario, dia, aberta}
var candidates: Dictionary = {}      # id -> {id, vaga, dados, pretensao, status, chega_dia, impressao, revelado, falas, salario, comeca_dia}
var admissions: Dictionary = {}      # id do funcionário -> dia de entrada
var rng := RandomNumberGenerator.new()
var interview_provider := Callable()
var dismissal_provider := Callable()
var _next := 1


func setup(s: OfficeSim) -> void:
	sim = s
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
	## Conta simplificada (em reais) para mostrar antes de demitir. O valor cobrado de fato é o do
	## OfficeSim._fire, devolvido por dismiss().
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
		t += float(out[k])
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
	var cost := float(rules.get("anuncio_custo", 0))
	sim.money -= cost
	sim.report["custos"] = float(sim.report.get("custos", 0.0)) + cost
	var n_r: Array = rules.get("candidatos_por_vaga", [2, 4])
	var d_r: Array = rules.get("dias_para_chegar", [0, 2])
	for i in rng.randi_range(int(n_r[0]), int(n_r[1])):
		var c := _make_candidate(v)
		c["chega_dia"] = sim.day + rng.randi_range(int(d_r[0]), int(d_r[1]))
		c["status"] = "a_caminho"
		candidates[c["id"]] = c
	sim._feed("Vaga aberta: %s (R$ %s). O anúncio custou R$ %s." % [cargo.get("nome", ""), OfficeSim._money(v["salario"]), OfficeSim._money(cost)], "info", "")
	vacancy_opened.emit(v)
	arrivals()
	return v


func close_vacancy(vaga_id: String) -> void:
	for v: Dictionary in vacancies:
		if v["id"] == vaga_id:
			v["aberta"] = false
	for c: Dictionary in candidates.values():
		if c["vaga"] == vaga_id and c["status"] in ["a_caminho", "aguardando", "entrevistado"]:
			c["status"] = "dispensado"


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
		"desespero": rng.randf()}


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
	var res: Dictionary
	if interview_provider.is_valid():
		res = interview_provider.call(c, {"perguntas": asked, "tom": tone})
	else:
		res = _default_interview(c, asked, tone)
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
	interview_done.emit(c, res)
	return res


func _default_interview(c: Dictionary, asked: Array, tone: String) -> Dictionary:
	var d: Dictionary = c["dados"]
	var tr: Dictionary = d.get("tracos", {})
	var falas: Array = []
	var rev := {}
	var imp := 0.0
	var complain := 0.0
	for t: Dictionary in tones():
		if t["id"] == tone:
			imp += float(t.get("impressao", 0.0))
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
		falas.append([str(d["apelido"]), str(ans[i]).replace("{pretensao}", OfficeSim._money(c["pretensao"]))])
		imp += float(q.get("impressao", 0.0))
		complain = maxf(complain, float(q.get("queixa_chance", 0.0)))
	return {"falas": falas, "impressao": imp, "revelado": rev, "queixa": rng.randf() < complain}


# ------------------------------------------------------------------ proposta e contratação

func accept_chance(cand_id: String, salary: float) -> float:
	var c: Dictionary = candidates.get(cand_id, {})
	if c.is_empty():
		return 0.0
	return sim.formula(str(rules.get("aceita_formula", "0.5")), {"oferta": salary, "pretensao": maxf(1.0, float(c["pretensao"])),
		"reputacao": sim.reputacao, "estilo": sim.estilo, "impressao": float(c["impressao"]), "desespero": float(c.get("desespero", 0.5))})


func offer(cand_id: String, salary: float) -> Dictionary:
	var c: Dictionary = candidates.get(cand_id, {})
	if c.is_empty() or not c["status"] in ["aguardando", "entrevistado"]:
		return {"aceitou": false, "motivo": "esse candidato não está mais no processo"}
	var ch := accept_chance(cand_id, salary)
	if rng.randf() > ch:
		c["status"] = "recusou"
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
	# primeiro dia: chega no horário, um pouco nervoso
	var t: Dictionary = DB.cfg("tempo", {})
	e.chegada_h = float(t.get("inicio", 9.0)) - 0.3
	e.saida_h = float(t.get("fim", 18.0))
	sim._add(e)
	admissions[e.id] = sim.day
	c["status"] = "empregado"
	c["funcionario"] = e.id
	e.lembrar(sim.day, "Primeiro dia na empresa.")
	sim._feed("%s começou hoje como %s." % [e.apelido, e.cargo], "bom", e.id)
	hired.emit(e)
	return e


# ------------------------------------------------------------------ demissão

func dismiss(id: String, justa_causa := false) -> Dictionary:
	var e: Employee = sim.by_id.get(id)
	if e == null or e.gone():
		return {"why": "essa pessoa não trabalha mais aqui"}
	var talk := {}
	if dismissal_provider.is_valid():
		talk = dismissal_provider.call(e, justa_causa)
	var est := rescission_estimate(e, justa_causa)
	var before := sim.money
	sim._fire(e, true)
	var cost := before - sim.money
	admissions.erase(id)
	dismissed.emit(id, cost)
	return {"custo": cost, "estimativa": est, "conversa": talk}


# ------------------------------------------------------------------ salvar

func to_save() -> Dictionary:
	return {"vagas": vacancies.duplicate(true), "candidatos": candidates.duplicate(true), "admissoes": admissions.duplicate(), "proximo": _next}


func from_save(d: Dictionary) -> void:
	vacancies = d.get("vagas", [])
	candidates = d.get("candidatos", {})
	admissions = d.get("admissoes", {})
	_next = int(d.get("proximo", 1))
