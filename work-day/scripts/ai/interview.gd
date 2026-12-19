class_name Interview
extends RefCounted
## Entrevista de emprego por conversa livre. O candidato tem personalidade própria (gerado pelo
## StaffGen) e responde pela mesma Dialogue, no tema "entrevista": pode exagerar a experiência se
## tiver pouca ética, ficar nervoso, se ofender com pergunta indevida e recusar a proposta se você
## foi grosso. As anotações mostram o que você descobriu (nem sempre a verdade).
##
## Interface com a estrutura de vagas e contratação (agente 1):
##   var iv := sim.ai.interview(ficha)      # ficha vem de sim.ai.candidates(n)
##   iv.ask("Me fala de você")              # -> {fala, ato, ...}
##   iv.done / iv.result                    # result: {status: contratado|dispensado|recusou|foi_embora, ficha, salario}
##   signal finished(result)                # a vaga e a folha ficam com quem chamou
## A ficha devolvida já serve para Employee.from_data (falta só a mesa).

signal finished(result: Dictionary)

var ai: NpcAI
var person: Employee
var data: Dictionary = {}
var notes: Array = []          # [{assunto, texto}]
var revealed: Dictionary = {}  # traço -> valor aproximado que você percebeu
var asking := 0
var exaggerated := false
var offended := 0
var done := false
var result: Dictionary = {}


func setup(owner: NpcAI, candidate: Dictionary) -> void:
	ai = owner
	data = candidate.duplicate(true)
	var r := RandomNumberGenerator.new()
	r.seed = hash(str(candidate.get("id", "")) + "|cand")
	person = Employee.from_data(data, r)
	person.estado["simpatia"] = 55.0
	person.estado["medo"] = 30.0 + (1.0 - person.t("sociabilidade")) * 30.0
	asking = int(roundf(person.salario * (1.0 + person.t("ambicao") * 0.25 + person.t("orgulho") * 0.1) / 100.0) * 100.0)
	ai.dialogue.set_topic(person, "entrevista")


func ask(typed: String) -> Dictionary:
	if done:
		return {"fala": "", "fim": true}
	var extra := {"tema": "entrevista", "campos": {"pretensao": _money(asking), "eu": person.apelido, "cargo": person.cargo.to_lower()},
		"vars": {"segredo": 0.0}}
	var res := ai.dialogue.talk(person, typed, "chefe", extra)
	for k: String in res["efeitos"]:
		person.add(k, float(res["efeitos"][k]))
	var c: String = res["consequencia"]
	match c:
		"ent_nota":
			notes.append({"assunto": res["texto"], "texto": res["fala"]})
		"ent_exagera":
			exaggerated = true
			notes.append({"assunto": "experiencia", "texto": res["fala"]})
		"ent_revela_traco":
			_reveal_trait(str(res["texto"]))
			notes.append({"assunto": res["texto"], "texto": res["fala"]})
		"ent_alerta":
			revealed["lealdade"] = "baixa"
			notes.append({"assunto": "alerta", "texto": "Falou mal do emprego anterior."})
		"ent_pretensao":
			notes.append({"assunto": "pretensao", "texto": "Pede R$ %s." % _money(asking)})
		"ent_ofende":
			offended += 1
		"ent_ofende_grave":
			offended += 2
			ai.sim.reputacao = clampf(ai.sim.reputacao - 4.0, 0.0, 100.0)
			ai.sim._feed("%s saiu da entrevista ofendido(a). Isso vai correr no mercado." % person.apelido, "ruim", "")
			if res["fim"]:
				_finish("foi_embora")
		"contrata":
			_finish("contratado")
		"candidato_recusa":
			_finish("recusou")
		"dispensa":
			_finish("dispensado")
	# grosseria em entrevista conta como ofensa também
	if res["intencao"] in ["xingar", "humilhar", "explicito", "preconceito"]:
		offended += 2
	if offended >= 3 and not done:
		person.estado["simpatia"] = 0.0
	return res


func _reveal_trait(topic: String) -> void:
	var p := person
	match topic:
		"defeito", "pressao":
			revealed["temperamento"] = _level(p.t("temperamento"))
			revealed["disciplina"] = _level(p.t("disciplina"))
		"qualidade":
			revealed["ambicao"] = _level(p.t("ambicao"))
			revealed["orgulho"] = _level(p.t("orgulho"))
		_:
			revealed["sociabilidade"] = _level(p.t("sociabilidade"))


static func _level(v: float) -> String:
	return "alta" if v > 0.66 else ("baixa" if v < 0.34 else "média")


func _finish(status: String) -> void:
	done = true
	var ficha := person.to_data()
	ficha["salario"] = float(asking) if status == "contratado" else person.salario
	ficha.erase("candidato")
	if exaggerated:
		# exagerou: rende menos do que prometeu
		ficha["habilidade"] = maxf(0.1, float(ficha["habilidade"]) - 0.08)
	result = {"status": status, "ficha": ficha, "salario": ficha["salario"], "anotacoes": notes, "percebido": revealed}
	finished.emit(result)


static func _money(v: float) -> String:
	var s := str(int(v))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += "."
		out += s[i]
	return out
