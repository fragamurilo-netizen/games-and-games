class_name Dialogue
extends RefCounted
## Conversa procedural. O jogador escreve o que quiser; o IntentParser entende a intenção e o tom,
## o NpcMind diz como a pessoa se sente em relação a quem fala, e as tabelas de
## data/ia/respostas.json escolhem o ATO da resposta (aceitar, retrucar, chorar, corresponder,
## mentir, dedurar...) por fórmulas com a personalidade, o estado, a memória e a relação. O NpcVoice
## transforma o ato em fala no jeito daquela pessoa. A consequência (queixa, caso, tarefa, processo,
## demissão) volta para quem chamou aplicar no jogo.
##
## Papéis: "chefe" (o jogador manda; padrão), "colega" (futuro modo funcionário), "chefe_npc" (NPC
## é o chefe do jogador), "conjuge" e "filho" (família em casa). Temas: "abordagem.<tipo>",
## "entrevista", "demissao", "romance", "tarefa".
##
## Modelo de linguagem local (opcional, futuro): `backend` recebe (prompt, fala_base) e devolve a
## fala reescrita. As regras continuam decidindo o ato e a consequência; o modelo só muda as
## palavras. O prompt sai de persona_prompt() e já carrega os limites de conteúdo.

const Continuity := preload("res://scripts/ai/conversation_memory.gd")
const DATA := "res://data/ia/respostas.json"

static var _data: Dictionary = {}

# OfficeSim já mantém a IA e o diálogo vivos. Evita reter o elenco ao sair.
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref() if _office != null else null
var rng := RandomNumberGenerator.new()
var company_id := ""
var boss_female := false
var backend: Callable = Callable()
var _expr: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_data = j if j is Dictionary else {}
	return _data


func setup(s: OfficeSim, seed := 0) -> void:
	_office = weakref(s) if s != null else null
	rng.seed = seed if seed != 0 else hash("dialogo|%d" % Time.get_ticks_usec())
	if s != null:
		company_id = str(s.company.get("id", ""))
		boss_female = s.boss_fem()


# ------------------------------------------------------------------ conversa

func conversation(e: Employee) -> Dictionary:
	if not e.mente.has("conversa"):
		e.mente["conversa"] = {"tema": "", "turnos": 0, "ultimo_ato": "", "ultima_intencao": "", "repetiu": 0}
	return e.mente["conversa"]


func set_topic(e: Employee, tema: String) -> void:
	var c := conversation(e)
	c["tema"] = tema
	c["turnos"] = 0


## A intenção com o tom na conta: palavrão pesado sem outra intenção forte é xingamento.
static func intent_of(p: Dictionary, papel := "chefe") -> String:
	var intent: String = p["intencao"]
	if float(p["grosseria"]) >= 1.5 and not intent in ["xingar", "humilhar", "cobrar", "mandar_trabalhar", "ameacar", "demitir", "pedir_desculpa", "piada"]:
		if p["ranking"].is_empty() or float(p["ranking"][0][0]) < float(p["grosseria"]) * 1.2:
			intent = "xingar"
	if float(p["explicito"]) >= 1.5 and papel != "filho":
		intent = "explicito"
	if float(p["preconceito"]) >= 1.0 and intent in ["xingar", "humilhar", "nada"]:
		intent = "preconceito"
	return intent


## O que a memória da conversa, a rotina e o enredo já sabem responder. {} se nada serve.
func known(e: Employee, p: Dictionary) -> Dictionary:
	return Continuity.resolve(sim, e, p, NpcMind.posture(e, sim.day), str(conversation(e).tema), intent_of(p))


func talk(e: Employee, typed: String, papel := "chefe", extra: Dictionary = {}, parsed: Dictionary = {}, found: Variant = null) -> Dictionary:
	var conv := conversation(e)
	var tema: String = str(extra.get("tema", conv["tema"]))
	var staff: Array = sim.staff if sim != null else extra.get("pessoas", [])
	var p := parsed if not parsed.is_empty() else IntentParser.parse(typed, staff, tema, e.id)
	var intent := intent_of(p, papel)
	if intent == conv.get("ultima_intencao", "") and not intent in ["aceitar", "recusar", "nada"]:
		conv["repetiu"] = int(conv.get("repetiu", 0)) + 1
	else:
		conv["repetiu"] = 0
	var day: int = sim.day if sim != null else int(extra.get("dia", 1))
	var post := NpcMind.posture(e, day)
	var vars := _vars(e, p, post, conv, papel, extra)
	var act := {}
	if sim != null and papel == "chefe" and extra.is_empty():
		act = Continuity.resolve(sim, e, p, post, tema, intent) if found == null else found
		if not act.is_empty():
			if act.id != "clarify":
				intent = "dialogo_" + str(act.id)
			act.acao = ""
			if tema == "abordagem.retorno" or (tema == "abordagem.pedir_aumento" and act.id == "raise"):
				act.tema = ""
	if act.is_empty():
		act = choose_act(papel, tema, intent, vars)
	if act.is_empty():
		act = choose_act(papel, tema, "nada", vars)
	var reg := NpcVoice.register_for(e, company_id, post)
	if act.has("registro"):
		reg = str(act["registro"])
	var fields := _fields(e, p, extra)
	var line := ""
	if act.has("line"):
		# A memória já variou a resposta. Só faltam os campos da pessoa e do projeto.
		line = act.line if act.id == "enredo" else NpcVoice.finish(act.line, e, reg, fields, rng, boss_female, true)
	else:
		line = NpcVoice.realize(str(act.get("fala", "")), e, reg, fields, rng, boss_female)
	if line == "":
		line = NpcVoice.realize("generico", e, reg, fields, rng, boss_female)
	# lembrança puxa o assunto de antes ("Depois de ontem...")
	if act.get("lembra", false) and post["ultimo_ruim"] != "" and float(post["raiva"]) > 0.35 and rng.randf() < 0.6:
		var ep := NpcMind.recent(e, day, [], 7)
		var key := "lembra_ruim_hoje" if not ep.is_empty() and int(ep["dia"]) == day else "lembra_ruim"
		var pre := NpcVoice.realize(key, e, reg, fields, rng, boss_female)
		if pre != "":
			line = pre + " " + line
	if backend.is_valid():
		var alt: Variant = backend.call(persona_prompt(e, papel, tema, typed, act, post), line)
		if alt is String and (alt as String).strip_edges() != "":
			line = alt
	conv["last_reply"] = line
	conv["turnos"] = int(conv["turnos"]) + 1
	conv["ultimo_ato"] = str(act.get("id", ""))
	conv["ultima_intencao"] = intent
	if act.has("tema"):
		conv["tema"] = str(act["tema"])
	var data_i := _intent_info(intent)
	var acao := str(act.get("acao", data_i.get("acao", "")))
	if papel != "chefe" or str(tema).begins_with("entrevista"):
		acao = str(act.get("acao", ""))
	return {"fala": line, "ato": str(act.get("id", "")), "intencao": intent, "acao": acao,
		"consequencia": str(act.get("consequencia", "")), "efeitos": act.get("efeitos", {}),
		"texto": str(act.get("texto", "")), "tema": conv["tema"], "fim": bool(act.get("fim", false)),
		"publico": bool(data_i.get("publico", false)) or bool(p["grito"]), "parse": p, "postura": post,
		"registro": reg, "extra_acao": "xingar" if float(p["grosseria"]) >= 1.0 and intent in ["cobrar", "mandar_trabalhar", "ameacar", "demitir"] else ""}


func choose_act(papel: String, tema: String, intent: String, vars: Dictionary) -> Dictionary:
	var d := data()
	var tables: Array = []
	var base_tema := tema.split(".")[0] if tema != "" else ""
	if papel != "chefe":
		tables.append(((d.get("papeis", {}) as Dictionary).get(papel, {}) as Dictionary).get(intent, []))
	if tema != "":
		tables.append(((d.get("temas", {}) as Dictionary).get(tema, {}) as Dictionary).get(intent, []))
		if base_tema != tema:
			tables.append(((d.get("temas", {}) as Dictionary).get(base_tema, {}) as Dictionary).get(intent, []))
	if papel == "chefe" or papel == "colega":
		tables.append((d.get("atos", {}) as Dictionary).get(intent, []))
	for t: Array in tables:
		if not t.is_empty():
			return _pick(t, vars)
	return {}


func _pick(opts: Array, vars: Dictionary) -> Dictionary:
	var scored: Array = []
	for o: Dictionary in opts:
		if o.has("se") and _f(str(o["se"]), vars) < 0.5:
			continue
		scored.append([_f(str(o.get("peso", "1")), vars) + rng.randf_range(-0.12, 0.12), o])
	if scored.is_empty():
		return opts[-1] if not opts.is_empty() else {}
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var best := float(scored[0][0])
	var top := scored.slice(0, 3)
	var total := 0.0
	for x: Array in top:
		total += exp((float(x[0]) - best) * 4.0)
	var r := rng.randf() * total
	for x: Array in top:
		r -= exp((float(x[0]) - best) * 4.0)
		if r <= 0.0:
			return x[1]
	return top[0][1]


func _f(src: String, vars: Dictionary) -> float:
	if sim != null:
		return sim.formula(src, vars)
	var names: Array = vars.keys()
	var key := src + "|" + ",".join(PackedStringArray(names))
	var ex: Expression = _expr.get(key)
	if ex == null:
		ex = Expression.new()
		if ex.parse(src, PackedStringArray(names)) != OK:
			push_error("fórmula inválida: " + src)
		_expr[key] = ex
	var r: Variant = ex.execute(vars.values(), null, false)
	if ex.has_execute_failed():
		return 0.0
	return (1.0 if r else 0.0) if r is bool else float(r)


static func _intent_info(id: String) -> Dictionary:
	for it: Dictionary in IntentParser.data().get("intencoes", []):
		if it["id"] == id:
			return it
	return {}


# ------------------------------------------------------------------ variáveis e campos

func _vars(e: Employee, p: Dictionary, post: Dictionary, conv: Dictionary, papel: String, extra: Dictionary) -> Dictionary:
	var ctx: Dictionary = {}
	if sim != null and e.present():
		ctx = sim._ctx(e)
	else:
		var base := sim.global_vars() if sim != null else {"hora": float(extra.get("hora", 19.0)), "dia": 1.0, "estilo": 0.0,
			"dinheiro": 0.0, "n": 1.0, "media_humor": 0.5, "media_estresse": 0.3, "media_satisfacao": 0.5, "projetos": 0.0,
			"atrasados": 0.0, "reputacao": 0.5, "almoco": 0.0, "expediente": 0.0}
		base.merge({"chefe_perto": 1.0, "prazo": 0.0, "hora_extra": 0.0, "amigos": 0.0, "crush": 0.0, "vezes": 0.0, "testemunhas": 0.0})
		ctx = e.vars(base)
	for k: String in ["raiva", "gratidao", "confia", "medo", "carinho", "intimidade", "humilhado"]:
		ctx["p_" + k] = float(post[k])
	for k: String in ["grosseria", "cortesia", "carinho", "explicito", "preconceito", "pressa", "reservado"]:
		ctx["f_" + k] = minf(float(p[k]), 4.0)
	ctx["f_grito"] = 1.0 if p["grito"] else 0.0
	ctx["f_pergunta"] = 1.0 if p["pergunta"] else 0.0
	ctx["confianca_parse"] = float(p["confianca"])
	ctx["turno"] = float(conv.get("turnos", 0))
	ctx["repetiu"] = float(conv.get("repetiu", 0))
	var hora := float(ctx.get("hora", 12.0))
	var norm: String = p["norm"]
	ctx["saudacao_errada"] = 1.0 if (norm.contains("bom dia") and hora >= 12.5) or (norm.contains("boa noite") and hora < 17.0) or (norm.contains("boa tarde") and hora < 11.5) else 0.0
	# público agora
	var wit := 0.0
	if sim != null and e.present():
		wit = float(sim.perception.gather(sim.layout, sim.staff, e.pos, e.id).size())
	ctx["testemunhas"] = wit
	ctx["publico"] = 1.0 if wit > 0.0 or p["grito"] else 0.0
	# colega citado
	var alvo: String = p["alvo"]
	ctx["tem_alvo"] = 1.0 if alvo != "" else 0.0
	ctx["rel_amizade"] = float(e.rel(alvo)["amizade"]) / 100.0 if alvo != "" else 0.0
	ctx["rel_atracao"] = float(e.rel(alvo)["atracao"]) / 100.0 if alvo != "" else 0.0
	var help := sim.social.recent_help(e.id, alvo, sim.day) if sim != null and alvo != "" else ""
	ctx["peer_support"] = float(help == "support")
	ctx["peer_review"] = float(help == "review")
	ctx["peer_welcome"] = float(help == "welcome")
	ctx["alvo_segredo"] = 0.0
	if alvo != "" and sim != null and sim.by_id.has(alvo):
		var o: Employee = sim.by_id[alvo]
		ctx["alvo_segredo"] = 1.0 if o.segredos.size() > o.segredos_conhecidos.size() else 0.0
	# trabalho agora
	ctx["enrolando"] = 1.0 if e.doing("enrolar") or e.doing("sinuca") or e.doing("descansar") or e.doing("conversar") else 0.0
	ctx["trabalhando"] = 1.0 if e.doing("trabalhar") else 0.0
	var tarefa: Dictionary = e.mente.get("tarefa", {})
	ctx["tarefa"] = 1.0 if not tarefa.is_empty() else 0.0
	ctx["tarefa_pronta"] = 1.0 if tarefa.get("feita", false) else 0.0
	ctx["tarefa_progresso"] = clampf(float(tarefa.get("feito", 0.0)) / maxf(0.01, float(tarefa.get("pontos", 1.0))), 0.0, 1.0)
	ctx["tarefa_atrasada"] = 1.0 if tarefa.get("atrasada", false) else 0.0
	ctx["produziu"] = clampf(e.trabalho_min_hoje / 240.0, 0.0, 1.0)
	ctx["vida_assunto"] = 1.0 if p["vida"] != "" else 0.0
	ctx["sabe_vida"] = 1.0 if str(p["vida"]) in e.conhecidos else 0.0
	ctx["tem_filhos"] = 1.0 if int(e.vida.get("filhos", 0)) > 0 else 0.0
	var ec := e.relationship_status()
	ctx["comprometido"] = 1.0 if ec.begins_with("casad") or ec.begins_with("namor") or ec.begins_with("noiv") or ec.begins_with("uniao") or ec == "noivo" else 0.0
	ctx["estagiario"] = 1.0 if e.cargo.to_lower().contains("estagi") else 0.0
	ctx["rival_existe"] = 1.0 if _rival(e) != null else 0.0
	ctx["amigo_existe"] = 1.0 if _friend(e) != null else 0.0
	ctx["prazo_dito"] = 1.0 if float(p["prazo_h"]) > 0.0 else 0.0
	ctx["prazo_apertado"] = 1.0 if float(p["prazo_h"]) > 0.0 and float(p["prazo_h"]) - hora < 2.0 else 0.0
	ctx["papel_conjuge"] = 1.0 if papel == "conjuge" else 0.0
	for k: String in extra.get("vars", {}):
		ctx[k] = extra["vars"][k]
	return ctx


func _fields(e: Employee, p: Dictionary, extra: Dictionary) -> Dictionary:
	var f := {"eu": e.apelido, "cargo": e.cargo.to_lower()}
	if e.mente.has("identity"):
		f["personal_voice"] = e.mente.identity.voice
	var fr := _friend(e)
	var rv := _rival(e)
	if fr != null:
		_person(f, "amigo", fr)
	if rv != null:
		_person(f, "rival", rv)
	if p["alvo"] != "" and sim != null and sim.by_id.has(p["alvo"]):
		_person(f, "colega", sim.by_id[p["alvo"]])
	var pet: Dictionary = e.vida.get("pet", {})
	if not pet.is_empty():
		f["pet"] = str(pet.get("nome", ""))
		f["pet_tipo"] = str(pet.get("tipo", ""))
	for k: String in ["time", "comida", "musica", "cafe"]:
		if str(e.vida.get(k, "")) != "" and not str(e.vida[k]).begins_with("não"):
			f[k] = str(e.vida[k])
	var gl := e.gostos()
	if not gl.is_empty():
		f["hobby"] = str(gl[0].get("nome", "")).to_lower()
	var nf := int(e.vida.get("filhos", 0))
	if nf > 0:
		f["filhos"] = "meu filho" if nf == 1 else "o caçula"
	if sim != null and not sim.projects.is_empty():
		f["projeto"] = str(sim.projects[0].get("nome", "o projeto"))
		f["cliente"] = str(sim.projects[0].get("cliente", "o cliente"))
	var tarefa: Dictionary = e.mente.get("tarefa", {})
	if not tarefa.is_empty():
		f["tarefa"] = str(tarefa.get("desc", "aquilo"))
		f["prazo"] = _fmt_h(float(tarefa.get("prazo_h", 18.0)))
	if p.get("intencao", "") == "dar_tarefa":
		f["tarefa"] = NpcAI._task_desc(str(p.get("texto", "")))
		if not f.has("prazo"):
			f["prazo"] = "o fim do dia"
	if float(p["prazo_h"]) > 0.0:
		f["prazo"] = _fmt_h(float(p["prazo_h"]))
	if sim != null:
		f["hora"] = sim.clock_text()
	f["empresa"] = str(sim.company.get("nome", "a empresa")) if sim != null else "a empresa"
	for k: String in extra.get("campos", {}):
		f[k] = extra["campos"][k]
	return f


static func _person(f: Dictionary, key: String, o: Employee) -> void:
	## {rival}, {o_rival} ("o Thiago"/"a Bruna"), {do_rival}, {pro_rival}, {ele_rival} e as versões
	## com maiúscula ({O_rival}, {Ele_rival}).
	var fem := o.sexo == "f"
	f[key] = o.apelido
	f["o_" + key] = ("a " if fem else "o ") + o.apelido
	f["O_" + key] = ("A " if fem else "O ") + o.apelido
	f["do_" + key] = ("da " if fem else "do ") + o.apelido
	f["pro_" + key] = ("pra " if fem else "pro ") + o.apelido
	f["ele_" + key] = "ela" if fem else "ele"
	f["Ele_" + key] = "Ela" if fem else "Ele"


static func _fmt_h(h: float) -> String:
	if h >= 24.0:
		return "amanhã"
	var hh := int(h)
	var mm := int(roundf((h - hh) * 60.0))
	return "%dh" % hh if mm == 0 else "%dh%02d" % [hh, mm]


func _friend(e: Employee) -> Employee:
	return _by_rel(e, true)


func _rival(e: Employee) -> Employee:
	return _by_rel(e, false)


func _by_rel(e: Employee, best: bool) -> Employee:
	if sim == null:
		return null
	var pick: Employee = null
	var v := 35.0 if best else -35.0
	for o: Employee in sim.staff:
		if o == e or o.gone():
			continue
		var a := float(e.rel(o.id)["amizade"])
		if (best and a > v) or (not best and a < v):
			v = a
			pick = o
	return pick


# ------------------------------------------------------------------ modelo de linguagem (futuro)

func persona_prompt(e: Employee, papel: String, tema: String, typed: String, act: Dictionary, post: Dictionary) -> String:
	## Ficha para um modelo local reescrever a fala. Não decide nada: o ato já foi escolhido.
	var traits := PackedStringArray()
	for t: String in e.tracos:
		traits.append("%s %d" % [t, roundi(float(e.tracos[t]) * 10)])
	var mem := PackedStringArray()
	for m: Dictionary in e.memoria.slice(0, 4):
		mem.append(str(m.get("texto", "")))
	return "\n".join([
		"Você é %s, %d anos, %s em %s. Fale em português do Brasil, uma ou duas frases." % [e.nome, e.idade, e.cargo, company_id],
		"Personalidade (0-10): " + ", ".join(traits),
		"Como você está: %s. Raiva do chefe %.1f, confiança %.1f, medo %.1f." % [e.feeling_word(), post["raiva"], post["confia"], post["medo"]],
		"Lembranças: " + " | ".join(mem),
		"Papel de quem fala com você: %s. Assunto: %s." % [papel, tema if tema != "" else "livre"],
		"Ele disse: \"%s\"" % typed,
		"Sua resposta tem que ser do tipo: %s (%s)." % [act.get("id", ""), act.get("texto", "")],
		"Limites: todos são adultos; nada sexual explícito, sem nudez; carinho e beijo só com consentimento; não invente fatos novos.",
	])
