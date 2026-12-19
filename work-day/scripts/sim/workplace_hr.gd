class_name WorkplaceHr
extends RefCounted
## RH da empresa: folha de pagamento, vagas, candidatos, entrevista, proposta, contratação e
## demissão. Regras em data/rh.json; candidatos saem do mesmo gerador do elenco (StaffGen).
## Lógica pura sobre o OfficeSim, testável headless.
##
signal vacancy_opened(v: Dictionary)
signal candidate_arrived(c: Dictionary)
signal interview_done(c: Dictionary, result: Dictionary)
signal hired(e: Employee)
signal dismissed(id: String, cost: float)

const DATA_PATH := "res://data/rh.json"

var _owner: WeakRef
var sim: OfficeSim:
	get: return _owner.get_ref() if _owner != null else null
var rules: Dictionary = {}
var vacancies: Array = []            # {id, cargo (dict), mesa, salario, dia, aberta}
var candidates: Dictionary = {}      # id -> {id, vaga, dados, pretensao, status, chega_dia, impressao, revelado, falas, salario, comeca_dia}
var admissions: Dictionary = {}      # id do funcionário -> dia de entrada
var rng := RandomNumberGenerator.new()
var last_morning := 0
var _next := 1


func setup(s: OfficeSim) -> void:
	_owner = weakref(s)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	rules = d if d is Dictionary else {}
	rng.seed = hash("rh:" + str(sim.company.get("id", "")) + ":" + str(sim.rng.seed))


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


func rescission_estimate(e: Employee) -> float:
	return e.salario * (0.5 if not e.segredos_resolvidos.is_empty() else 2.0)


func _working() -> bool:
	return sim != null and not sim.day_over and sim.pending_event.is_empty() and not bool(sim.boss.get("offsite", false))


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
	if not _working():
		return {"why": "fora do expediente disponível"}
	var cost := float(rules.get("anuncio_custo", 0))
	if sim.money < cost:
		return {"why":"caixa insuficiente para o anúncio"}
	if vacancies.size() >= 48 or candidates.size() >= 144:
		return {"why":"limite de registros desta campanha"}
	var cargo: Dictionary = {}
	for c: Dictionary in cargos():
		if str(c.get("id", "")) == cargo_id:
			cargo = c
	if cargo.is_empty():
		return {"why": "esse cargo não existe nesta empresa"}
	if vacancies.any(func(v: Dictionary) -> bool: return v.aberta and v.cargo.id == cargo_id):
		return {"why":"já há um anúncio aberto para esse cargo"}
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
		c["chega_dia"] = sim.day + rng.randi_range(int(d_r[0]), int(d_r[1]))
		c["status"] = "a_caminho"
		candidates[c["id"]] = c
	sim._feed("Vaga aberta: %s (R$ %s). O anúncio custou R$ %s." % [cargo.get("nome", ""), OfficeSim._money(v["salario"]), OfficeSim._money(cost)], "info", "")
	vacancy_opened.emit(v)
	arrivals()
	return v


func close_vacancy(vaga_id: String) -> void:
	if not _working(): return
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
	d["id"] = "%s_c%d" % [sim.company.id, _next]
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
	if not _working():
		return {"why":"entrevista indisponível"}
	var c: Dictionary = candidates.get(cand_id, {})
	if c.is_empty() or c.status != "aguardando":
		return {"why":"esse candidato não está aguardando entrevista"}
	var res := _default_interview(c, asked, tone)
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
	if not _working():
		return {"aceitou":false, "motivo":"expediente indisponível"}
	if not is_finite(salary) or salary < 1000.0 or salary > 50000.0 or sim.money < salary:
		return {"aceitou":false, "motivo":"valor inválido ou não coberto pelo caixa"}
	if c.is_empty() or c.status != "entrevistado":
		return {"aceitou":false, "motivo":"não há entrevista ativa desse candidato"}
	if not vacancies.any(func(v: Dictionary) -> bool: return v.id == c.vaga and v.aberta):
		return {"aceitou":false, "motivo":"a vaga foi encerrada"}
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
	if sim.day <= last_morning: return out
	last_morning = sim.day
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
	var actor_rng := RandomNumberGenerator.new()
	actor_rng.seed = hash(d.id)
	var e := Employee.from_data(d, actor_rng)
	e.status = "casa"
	e.pos = sim.layout.entrance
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

func dismiss(id: String) -> Dictionary:
	var person: Employee = sim.by_id.get(id)
	if not _working() or person == null or person.gone():
		return {"why":"vínculo indisponível"}
	var est := rescission_estimate(person)
	if sim.money < est:
		return {"why":"caixa insuficiente para a rescisão"}
	var before := sim.money
	sim._fire(person, true)
	var cost := before - sim.money
	dismissed.emit(id, cost)
	return {"custo":cost,"estimativa":est}


func to_save() -> Dictionary:
	if vacancies.is_empty() and candidates.is_empty():
		return {}
	return {"v":1, "vagas":vacancies.duplicate(true), "candidatos":candidates.duplicate(true), "admissoes":admissions.duplicate(),
		"proximo":_next, "ultimo_dia":last_morning, "rng_state":str(rng.state)}


static func valid_state(ledger: Variant, cid: String) -> bool:
	if not ledger is Dictionary or ledger.get("v") != 1 or not ledger.get("vagas") is Array or not ledger.get("candidatos") is Dictionary or not ledger.get("admissoes") is Dictionary:
		return false
	if ledger.vagas.size() > 48 or ledger.candidatos.size() > 160 or ledger.admissoes.size() > 48 or not _int_between(ledger.get("proximo"),1,20000) or not _int_between(ledger.get("ultimo_dia"),0,100000):
		return false
	if not ledger.get("rng_state") is String or not (ledger.rng_state as String).is_valid_int():
		return false
	var vacancy_ids := {}
	for v: Variant in ledger.vagas:
		if not v is Dictionary or not v.get("id") is String or not v.id.begins_with("vaga_") or not v.get("cargo") is Dictionary or not v.get("mesa") is String or not v.get("aberta") is bool:
			return false
		if vacancy_ids.has(v.id) or not _val(v.get("salario"),1,1000000) or not _int_between(v.get("dia"),1,100000):
			return false
		vacancy_ids[v.id] = true
	var active_ids := {}
	for k: Variant in ledger.candidatos.keys():
		var c: Variant = ledger.candidatos[k]
		if not k is String or not k.begins_with("cand_") or not c is Dictionary or c.get("id") != k or not vacancy_ids.has(c.get("vaga")) or not c.get("dados") is Dictionary:
			return false
		if c.get("status") not in ["a_caminho","aguardando","entrevistado","contratado","empregado","recusou","dispensado"]:
			return false
		if not _int_between(c.get("chega_dia"),1,100000) or not _int_between(c.get("comeca_dia"),-1,100000) or not _val(c.get("salario"),0,50000) or not _val(c.get("pretensao"),1,50000):
			return false
		if not c.get("revelado") is Dictionary or not c.get("falas") is Array or c.falas.size() > 16 or not _val(c.get("impressao"),-1,1):
			return false
		var d: Dictionary = c.dados
		if not d.get("id") is String or not d.get("nome") is String or not d.get("apelido") is String or not d.get("mesa") is String or not d.get("aparencia") is Dictionary:
			return false
		if c.status == "empregado":
			var person: Variant = c.get("funcionario")
			if not person is String or not person.begins_with(cid+"_c") or active_ids.has(person) or not ledger.admissoes.has(person) or not _int_between(ledger.admissoes[person],1,100000):
				return false
			active_ids[person] = true
	return active_ids.size() == ledger.admissoes.size()


static func _val(v: Variant, lo: float, hi: float) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) >= lo and float(v) <= hi


static func _int_between(v: Variant,lo: int,hi: int) -> bool:
	return _val(v,float(lo),float(hi)) and float(v) == floorf(float(v))


func from_save(d: Dictionary) -> void:
	if d.is_empty():
		return
	vacancies = d.vagas.duplicate(true)
	candidates = d.candidatos.duplicate(true)
	admissions = d.admissoes.duplicate()
	_next = int(d.proximo)
	last_morning = int(d.ultimo_dia)
	rng.state = int(d.rng_state)
	for c: Dictionary in candidates.values():
		if c.status != "empregado" or sim.by_id.has(c.funcionario):
			continue
		var profile: Dictionary = c.dados.duplicate(true)
		profile["id"] = c.funcionario
		profile["salario"] = c.salario
		var actor_rng := RandomNumberGenerator.new()
		actor_rng.seed = hash(profile.id)
		var e := Employee.from_data(profile, actor_rng)
		e.status = "casa"
		sim._add(e)
