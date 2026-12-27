extends Node
## Testa a IA dos NPCs sem tela: conversas livres com pessoas diferentes, demissão conversada,
## entrevista, romance, família, e um dia com o chefe rondando o escritório.
## godot --headless --path . -- --tool=ia_test --empresa=agencia [--seed=7] [--parte=tudo|conversa|dia]

var sim: OfficeSim
var fails := 0


func _ready() -> void:
	var args := {"empresa": "agencia", "seed": "7", "parte": "tudo"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	# O roteiro também escolhe colegas e respostas. Repetir uma semente precisa
	# reproduzir esses gestos, não só o sorteio interno do escritório.
	seed(int(args["seed"]))
	sim = OfficeSim.new()
	sim.setup(args["empresa"], "m", int(args["seed"]))
	_run_until(10.5)
	print("== %s, %s, %d pessoas" % [sim.company["nome"], sim.clock_text(), sim.active_staff().size()])
	if args["parte"] in ["tudo", "conversa"]:
		_conversations()
		_firing()
		_interview()
		_romance()
		_family()
		_parser_cases()
	if args["parte"] in ["tudo", "dia"]:
		_day_with_boss()
		_supervision(args["empresa"])
	if not DB.errors.is_empty():
		print("ERROS DB: ", DB.errors)
		fails += 1
	print("\nfalhas: %d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func _run_until(h: float) -> void:
	var guard := 0
	while sim.hour < h and not sim.day_over and guard < 20000:
		sim.tick(0.5)
		if not sim.pending_event.is_empty():
			sim.choose(0)
		guard += 1


func _near(e: Employee) -> void:
	sim.boss["pos"] = e.pos + Vector3(0.9, 0, 0.3)
	sim.boss["moving"] = false
	sim.boss["task"] = {}


func _talk(e: Employee, line: String) -> Dictionary:
	_near(e)
	var r := sim.ai.chat(e.id, line)
	print("   Você: %s\n   %s [%s · %s → %s]: %s" % [line, e.apelido, r.get("registro", ""), r.get("intencao", ""), r.get("ato", ""), r.get("fala", "")])
	if str(r.get("fala", "")) == "" and not e.gone():
		print("   !! fala vazia")
		fails += 1
	if str(r.get("fala", "")).contains("{") or str(r.get("fala", "")).contains("#"):
		print("   !! campo não preenchido")
		fails += 1
	return r


func _pick(by: Callable) -> Employee:
	var best: Employee = null
	var bv := -INF
	for e: Employee in sim.active_staff():
		if not e.present():
			continue
		var v: float = by.call(e)
		if v > bv:
			bv = v
			best = e
	return best


func _desc(e: Employee) -> String:
	return "%s, %d, %s (temperamento %.1f, orgulho %.1f, medo %.0f, sociável %.1f, ética %.1f)" % [e.nome, e.idade, e.cargo,
		e.t("temperamento"), e.t("orgulho"), e.estado["medo"], e.t("sociabilidade"), e.t("etica")]


func _conversations() -> void:
	var people: Array[Employee] = []
	for f: Callable in [
		func(e: Employee) -> float: return e.t("temperamento") + e.t("orgulho"),
		func(e: Employee) -> float: return (1.0 - e.t("orgulho")) + e.v("medo") - e.t("temperamento"),
		func(e: Employee) -> float: return e.t("sociabilidade") + (1.0 - e.t("etica")),
		func(e: Employee) -> float: return e.t("disciplina") + e.t("etica") - e.t("sociabilidade")]:
		var p := _pick(func(e: Employee) -> float: return -INF if e in people else f.call(e))
		if p != null:
			people.append(p)
	var colega := ""
	var script := ["Bom dia!", "Tudo bem com você?", "Me conta uma fofoca", "O que você acha d{X}?", "Cadê aquele relatório? Tá atrasado!",
		"Preciso que você faça a apresentação do cliente até as 16h", "Parabéns, mandou muito bem no projeto", "Você é um incompetente, porra",
		"Desculpa, exagerei com você", "Qual a sua opinião sobre a empresa?", "Kkkk relaxa, to zoando", "Tchau, até amanhã"]
	for e: Employee in people:
		print("\n-- Conversa com ", _desc(e))
		var other: Employee = null
		for o: Employee in sim.active_staff():
			if o != e and absf(float(e.rel(o.id)["amizade"])) > 25.0:
				other = o
				break
		if other == null:
			other = sim.active_staff()[0] if sim.active_staff()[0] != e else sim.active_staff()[1]
		for line: String in script:
			line = line.replace("d{X}", ("da " if other.sexo == "f" else "do ") + other.apelido)
			if e.gone():
				print("   (%s foi embora)" % e.apelido)
				break
			_talk(e, line)
		sim.ai.end_chat(e.id)


func _firing() -> void:
	var e := _pick(func(x: Employee) -> float: return x.habilidade * -1.0 + randf() * 0.1)
	print("\n-- Demissão: ", _desc(e))
	_talk(e, "Senta aí. Você está demitido.")
	_talk(e, "Por quê? É corte de custos, não é nada pessoal.")
	if not e.gone():
		_talk(e, "Sinto muito mesmo, conta comigo pra referência")
	print("   status: %s | processos: %d" % [e.status, sim.processos.size()])
	if not e.gone():
		print("   !! não saiu")
		fails += 1


func _interview() -> void:
	var cands := sim.ai.candidates(2)
	for c: Dictionary in cands:
		var iv := sim.ai.interview(c)
		print("\n-- Entrevista: %s, %d, %s (ética %.1f, ambição %.1f, sociável %.1f)" % [c["nome"], c["idade"], c["cargo"],
			c["tracos"]["etica"], c["tracos"]["ambicao"], c["tracos"]["sociabilidade"]])
		var lines := ["Bom dia, pode sentar", "Me conta sobre você", "Qual a sua experiência?", "Qual seu maior defeito?",
			"Por que saiu do último emprego?", "Qual sua pretensão salarial?", "Você pretende ter filhos?", "Você está contratado!"]
		if c == cands[1]:
			lines = ["Oi", "Fala de você", "Como você lida com pressão?", "Qual seu ponto forte?", "Por que quer trabalhar aqui?",
				"Alguma pergunta?", "Infelizmente vamos seguir com outro candidato"]
		for l: String in lines:
			if iv.done:
				break
			var r := iv.ask(l)
			print("   Você: %s\n   %s [%s → %s]: %s" % [l, c["apelido"], r.get("intencao", ""), r.get("ato", ""), r.get("fala", "")])
		print("   resultado: %s | anotações: %d | percebido: %s" % [iv.result.get("status", "em aberto"), iv.notes.size(), iv.revealed])


func _romance() -> void:
	var e := _pick(func(x: Employee) -> float: return x.atracao_chefe + x.t("romantismo") * 0.5 - (1.0 if x.recusou else 0.0))
	print("\n-- Romance: %s (atração %.2f, romantismo %.1f)" % [_desc(e), e.atracao_chefe, e.t("romantismo")])
	var old := e.atracao_chefe
	e.atracao_chefe = maxf(e.atracao_chefe, 0.8)   # só no teste, para mostrar o caminho consentido
	for l: String in ["Você tá linda hoje", "Bora tomar uma cerveja depois do expediente?", "Vem comigo num lugar mais reservado"]:
		_talk(e, l)
	print("   caso: %s | encontros: %d" % [e.caso, e.encontros])
	sim.ai.end_chat(e.id)
	# e o lado do não: alguém sem interesse
	var n := _pick(func(x: Employee) -> float: return -x.atracao_chefe + x.t("etica"))
	print("\n-- Flerte sem interesse: %s (atração %.2f)" % [_desc(n), n.atracao_chefe])
	for l: String in ["Você tá linda hoje", "Que sorriso, hein", "Vem cá, me dá um beijo"]:
		_talk(n, l)
	print("   recusou: %s | assédio: %d | queixas: %d | processos: %d" % [n.recusou, n.assedio, n.queixas, sim.processos.size()])
	sim.ai.end_chat(n.id)
	e.atracao_chefe = old


func _family() -> void:
	var fam: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ia/familia.json"))
	var d := Dialogue.new()
	d.setup(null, 3)
	var wife := Employee.from_data(fam["conjuge_f"])
	var kid := Employee.from_data(fam["filho"])
	kid.idade = int(fam["filho"]["idade_real"])
	print("\n-- Em casa")
	for pair: Array in [[wife, "conjuge", "Oi amor, cheguei"], [wife, "conjuge", "Como foi seu dia?"], [wife, "conjuge", "Você tá linda hoje"],
			[kid, "filho", "Oi filhão!"], [kid, "filho", "Como foi a escola?"], [kid, "filho", "Parabéns pelo desenho"], [kid, "filho", "Você tá linda"]]:
		var r := d.talk(pair[0], pair[2], pair[1], {"hora": 19.5})
		print("   Você: %s\n   %s [%s → %s]: %s" % [pair[2], (pair[0] as Employee).apelido, r["intencao"], r["ato"], r["fala"]])
	# filho nunca entra em romance
	var r2 := d.talk(kid, "Você tá lindo, me dá um beijo", "filho", {"hora": 19.5})
	if r2["ato"] != "ue":
		print("   !! filho respondeu fora da tabela de família: ", r2["ato"])
		fails += 1


func _parser_cases() -> void:
	print("\n-- Parser")
	var cases := {"Cadê o relatório, seu idiota?": "cobrar", "bom dia chefe": "cumprimentar", "volta pro trabalho": "mandar_trabalhar",
		"preciso que vc faça a planilha até as 15h": "dar_tarefa", "vc ta demitido": "demitir", "obg pela ajuda": "agradecer",
		"vamos jantar sexta?": "sair_junto", "me perdoa, exagerei": "pedir_desculpa", "o que vc acha da empresa?": "pedir_opiniao",
		"parabéns!!": "elogiar", "seu imbecil": "xingar", "pode ir pra casa mais cedo": "folga", "me traz um café": "pedir_cafe"}
	for t: String in cases:
		var p := IntentParser.parse(t, sim.staff)
		var ok: bool = p["intencao"] == cases[t]
		print("   %s \"%s\" → %s (grosseria %.1f, prazo %.1f)" % ["ok" if ok else "!!", t, p["intencao"], p["grosseria"], p["prazo_h"]])
		if not ok:
			fails += 1


func _day_with_boss() -> void:
	print("\n-- Dia com o chefe rondando")
	var approached := 0
	sim.ai.approached.connect(func(id: String, text: String, kind: String) -> void:
		approached += 1
		print("   %s %s veio falar (%s): %s" % [sim.clock_text(), sim.by_id[id].apelido, kind, text]))
	var steps := 0
	var stand_until := 0.0
	while not sim.day_over and steps < 40000:
		sim.tick(0.5)
		if not sim.pending_event.is_empty():
			sim.choose(0)
		steps += 1
		if sim.abs_min > stand_until and not bool(sim.boss["moving"]) and sim.hour > 9.0 and sim.hour < 17.5:
			var cands := sim.active_staff().filter(func(e: Employee) -> bool: return e.present() and not e.moving)
			if not cands.is_empty():
				var e: Employee = cands[randi() % cands.size()]
				sim.boss_walk_to(e.pos + Vector3(1.2, 0, 0.6))
				stand_until = sim.abs_min + 14.0
		# responde quem vier falar
		for e: Employee in sim.active_staff():
			var ab := sim.ai.pending_approach(e.id)
			if not ab.is_empty() and ab.get("dito", false) and randf() < 0.05:
				var reply: String = ["Pode ser", "Agora não", "Me fala mais"][randi() % 3]
				var r := sim.ai.chat(e.id, reply)
				print("      Você: %s → %s: %s" % [reply, e.apelido, r["fala"]])
				sim.ai.end_chat(e.id)
	print("   fim às %s, dia_acabou=%s, passos=%d, evento=%s, chefe=%s" % [sim.clock_text(), sim.day_over, steps, not sim.pending_event.is_empty(), sim.boss["task"]])
	print("   estatísticas: ", sim.ai.stats)
	var agendas := 0
	for e: Employee in sim.staff:
		for it: Dictionary in e.mente.get("agenda", []):
			if it["feito"]:
				agendas += 1
	print("   compromissos de agenda cumpridos: ", agendas)
	print("   feed (últimos 14):")
	for i in mini(14, sim.log.size()):
		print("      ", sim.log[i]["hora"], " ", sim.log[i]["texto"])
	if int(sim.ai.stats["disfarces"]) == 0 and int(sim.ai.stats["nervosos"]) == 0 and int(sim.ai.stats["vigiados"]) == 0:
		print("   !! ninguém reagiu ao chefe")
		fails += 1


func _supervision(company: String) -> void:
	# O turno pode não coincidir com uma pausa. Exigimos o disfarce e o efeito
	# de produção em um encontro controlado com alguém que teme a chefia.
	var office := OfficeSim.new()
	office.setup(company, "m", 54)
	var e := office.staff[0]
	office._release(e)
	e.act = DB.activities.enrolar
	e.phase = "fazendo"
	e.moving = false
	e.estado.medo = 100
	e.tracos.orgulho = 0.0
	e.tracos.etica = 0.0
	e.mente.chefe_perto = false
	office.boss.pos = e.pos
	office.ai._presence(e, 0.5)
	if office.ai.stats.disfarces != 1 or not e.doing("trabalhar") or not is_equal_approx(office.ai.on_work(e, 1.0), 0.35):
		print("   !! não disfarçou ao ser visto na pausa")
		fails += 1
