class_name NpcAI
extends RefCounted
## O cérebro dos funcionários por cima da simulação (OfficeSim). Cuida de:
## - presença do chefe: disfarçar quando você chega (largar o celular, fingir trabalho), ficar
##   nervoso, avisar os colegas, reagir a ser vigiado (render mais, errar, se irritar);
## - agenda do dia (reunião, café, almoxarifado, impressora) e tarefas que você passa por conversa;
## - iniciativas: a pessoa decide vir falar com você (pedir aumento, folga, reclamar de colega,
##   entregar tarefa, flertar, contar fofoca, pedir ajuda, puxar papo) ou ir ao RH sozinha;
## - conversa livre com o chefe (Dialogue) e as consequências dela, incluindo demissão conversada,
##   romance consentido com corte de cena e o risco de flagra.
## Tudo em data/ia/. A simulação chama tick(), decide_bonus(), on_work() e on_boss_action().

signal approached(id: String, text: String, kind: String)    # alguém veio falar com você
signal private_scene(id: String, place: String)              # cena romântica: a tela corta (fade)
signal caught(witness: String, what: String)                 # flagra (cena reservada ou momento privado)
signal fired(id: String, lawsuit: bool)                      # demissão concluída na conversa

const Chat := preload("res://scripts/ai/chat_context.gd")
const DATA := "res://data/ia/iniciativas.json"
const SLACK := ["enrolar", "sinuca", "descansar", "conversar"]
const SIM_CONSEQ := ["revela_capitulo", "revela_vida", "revela_fofoca", "queixa_rh", "assedio", "processo",
	"pede_demissao", "revida", "chora", "sai_cedo", "hora_extra", "acelera", "vai_cafe", "caso", "encontro",
	"recusa_flerte", "fim_caso", "fim_caso_vinganca", "confessa"]

## Respostas curtas: valem para quem perguntou por último (papo livre ou diálogo de regras).
const REPLIES := ["sim", "nao", "resposta", "talvez", "riso", "interjeicao", "porque", "como_assim", "confirma", "e_dai", "repetiu", "aceno", "brincadeira"]
## Intenções com regra e consequência próprias. Se são com a pessoa, quem responde é o Dialogue.
const GRAVE := ["demitir", "promover", "dar_aumento", "dar_bonus", "cortar_salario", "ameacar"]
const RULED := ["demitir", "promover", "dar_aumento", "dar_bonus", "cortar_salario", "ameacar", "humilhar", "folga", "pedir_hora_extra", "mandar_trabalhar", "cobrar", "sair_junto",
	"convidar_reservado", "terminar", "elogiar", "elogiar_publico", "pedir_cafe", "dar_tarefa", "confrontar", "consolar", "agradecer", "pedir_desculpa", "pedir_fofoca", "aceitar", "recusar", "preconceito", "explicito", "flertar"]
## Certeza mínima do papo livre para passar na frente da intenção que o sistema de regras leu.
const SURE := {"nada": 0.3, "conversar": 0.5, "piada": 0.62, "perguntar_vida": 0.7, "perguntar_estado": 0.8, "cumprimentar": 0.7, "perguntar_colega": 0.7, "pedir_opiniao": 0.7, "perguntar_trabalho": 0.9, "explicar": 0.6, "despedir": 0.95, "xingar": 0.85}
const BOND_LINE := {"yes": "corresponde", "date": "aceita_sair", "no": "limite", "committed": "comprometido", "stay": "caso", "withdraw": "limite", "harass": "ja_disse"}
const INSULT := {"chora": "chora", "rh": "queixa_rh", "explode": "revida", "devolve": "revida", "demite": "pede_demissao"}

# OfficeSim já mantém a IA e o diálogo vivos. Evita reter o elenco ao sair.
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref() if _office != null else null
var dialogue := Dialogue.new()
var papo := FreeTalk.new()     # conversa sem roteiro
var dinner := preload("res://scripts/ai/dinner.gd").new()
var life := preload("res://scripts/ai/personal_life.gd").new()
var world := preload("res://scripts/ai/office_awareness.gd").new()
var _individuality := preload("res://scripts/ai/individuality.gd").new()
var rng := RandomNumberGenerator.new()
var data: Dictionary = {}
var _cooperation: Dictionary = {}
var stats := {"disfarces": 0, "nervosos": 0, "iniciativas": 0, "conversas": 0, "tarefas": 0, "tarefas_feitas": 0,
	"queixas_sozinhas": 0, "flagras": 0, "vigiados": 0}
var _next_scan: Dictionary = {}
var _last_global_talk := -9999.0
var _chat_after: Dictionary = {}     # id -> "depois" acumulado na conversa
var _sic_after := {}                 # id -> quem a pessoa topou ir enfrentar quando a conversa acabar


func setup(s: OfficeSim) -> void:
	_office = weakref(s) if s != null else null
	rng.seed = hash("ia|%d" % s.rng.seed)
	dialogue.setup(s, rng.randi())
	papo.setup(s, rng.seed)
	world.setup(s)
	s.social.world = world
	life.setup(s)
	dinner.setup(s)
	s.social.life = life
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	data = j if j is Dictionary else {}
	_cooperation = data.get("cooperation", {})
	_individuality.setup(s)


func personality(e: Employee) -> Dictionary:
	return _individuality.describe(e)


# ------------------------------------------------------------------ ganchos da simulação

func on_day_start(e: Employee) -> void:
	## Monta a agenda do dia na chegada.
	var ag: Array = []
	var v := e.vars({"energia": e.v("energia")})
	v["cargo_chefia"] = 1.0 if _chefia(e) else 0.0
	v["cargo_estagio"] = 1.0 if e.cargo.to_lower().contains("estagi") else 0.0
	for it: Dictionary in (data.get("rotina", {}) as Dictionary).get("itens", []):
		if sim.formula(str(it.get("para", "1")), v) < 0.5:
			continue
		var hr: Array = it["hora"]
		ag.append({"atividade": it["atividade"], "hora": rng.randf_range(float(hr[0]), float(hr[1])),
			"janela": float(it.get("janela", 0.75)), "bonus": float(it.get("bonus", 1.0)), "feito": false})
	e.mente["agenda"] = ag
	_individuality.start_day(sim, e)
	sim.bonds.new_day(e)
	life.begin(e)
	e.mente.erase("world_action")
	e.mente.erase("world_focus")
	e.mente.erase("fingindo_ate")
	e.mente.erase("check_in")
	e.mente.erase("peer_plan")
	e.mente.erase("reviewed_at")
	e.mente.erase("abordagem")
	if str(e.mente.get("conversa", {}).get("tema", "")).begins_with("abordagem"):
		dialogue.set_topic(e, "")
	e.mente["chefe_perto"] = false
	e.mente["vigiado"] = 0.0


func decide_bonus(e: Employee, act_id: String) -> float:
	var b := _individuality.bonus(e, act_id) + life.bonus(e, act_id)
	if e.mente.has("world_action"):
		b += world.bonus(e, act_id)
	if act_id == "trabalhar" and sim.abs_min < float(e.mente.get("world_focus", -1.0)):
		b += float(world.data.settings.focus_bonus)
	if act_id in ["descansar", "almocar", "agua"] and float(e.mente.get("dialogo", {}).get("pause_until", -1.0)) > sim.abs_min:
		b += 1.8 if act_id == "descansar" or (act_id == "almocar" and e.v("fome") > 0.6) else 0.6
	if act_id == "conversar" and e.mente.has("peer_plan"):
		b += float(e.mente.peer_plan.bonus)
	if act_id == "conversar":
		b += sim.rumors.itch(e)
	for it: Dictionary in e.mente.get("agenda", []):
		if it["feito"] or it["atividade"] != act_id:
			continue
		if sim.hour >= float(it["hora"]) and sim.hour <= float(it["hora"]) + float(it["janela"]):
			b += float(it["bonus"])
	var tarefa: Dictionary = e.mente.get("tarefa", {})
	if act_id == "trabalhar" and not tarefa.is_empty() and not tarefa.get("feita", false):
		var left := float(tarefa["prazo_h"]) - (sim.hour + (sim.day - int(tarefa["dia"])) * 24.0)
		b += 0.35 + e.t("disciplina") * 0.3 + e.t("lealdade") * 0.15 + clampf(1.5 - left, 0.0, 1.5) * 0.4
	if act_id == "trabalhar" and float(e.mente.get("vigiado", 0.0)) > 2.0:
		b += 0.3 + e.v("medo") * 0.6
	if act_id in SLACK and sim.boss_near(e):
		b -= 0.4 * e.v("medo")
	return b


func on_start(e: Employee, act_id: String) -> void:
	_individuality.started(e, act_id)
	if e.mente.get("world_action", {}).get("id") == act_id:
		e.mente.erase("world_action")
	if act_id in ["descansar", "almocar", "agua"] and e.mente.has("dialogo"):
		e.mente.dialogo.erase("pause_until")
	if act_id != "conversar":
		e.mente.erase("peer_plan")
	for it: Dictionary in e.mente.get("agenda", []):
		var elapsed := sim.hour - float(it["hora"])
		if not it["feito"] and it["atividade"] == act_id and elapsed >= 0.0 and elapsed <= float(it["janela"]):
			it["feito"] = true
			if e.mente.get("activity_reason") not in ["agreed", "habit", "task", "welcome", "review", "support"]:
				e.mente.activity_reason = "schedule"
			break


func on_work(e: Employee, pts: float) -> float:
	## Ajusta os pontos produzidos (fingir trabalho rende pouco; vigiado e nervoso erra) e avança a
	## tarefa passada em conversa. Devolve os pontos que valem.
	if sim.abs_min < float(e.mente.get("world_focus", -1.0)):
		pts *= float(world.data.settings.efficiency)
	if e.mente.has("reviewed_at"):
		var age := sim.abs_min - float(e.mente.reviewed_at)
		var focus := maxf(0.0, 1.0 - age / float(_cooperation.focus_min))
		pts *= 1.0 + focus * float(_cooperation.efficiency)
		if focus <= 0.0:
			e.mente.erase("reviewed_at")
	if sim.abs_min < float(e.mente.get("fingindo_ate", -1.0)):
		pts *= 0.35
	if float(e.mente.get("vigiado", 0.0)) > 2.0:
		var anx := e.v("medo") * (1.0 - e.t("orgulho")) * (1.0 - e.habilidade)
		pts *= 1.0 + e.t("disciplina") * 0.25 - anx * 0.6
	var tarefa: Dictionary = e.mente.get("tarefa", {})
	if not tarefa.is_empty() and not tarefa.get("feita", false):
		tarefa["feito"] = float(tarefa["feito"]) + pts
		tarefa["qualidade_soma"] = float(tarefa.get("qualidade_soma", 0.0)) + pts * (0.5 + e.habilidade * 0.5 + e.v("motivacao") * 0.3 - e.v("estresse") * 0.3)
		if float(tarefa["feito"]) >= float(tarefa["pontos"]):
			tarefa["feita"] = true
			stats["tarefas_feitas"] += 1
			sim._feed("%s terminou o que você pediu: %s." % [e.apelido, tarefa["desc"]], "bom", e.id)
	return pts


func on_boss_action(e: Employee, a: Dictionary, public: bool, senses: Dictionary = {}) -> void:
	## Cada coisa que o chefe faz vira lembrança com valência, que pesa nas próximas conversas.
	_individuality.react(sim, e, str(a.get("id", "")))
	if a.get("id") in world.DIRECT:
		world.notice(a.id, e, {"senses": senses})
	Dialogue.Continuity.action(sim, e, str(a.get("id", "")))
	var est := float(a.get("estilo", 0.0))
	var val := clampf(est / 2.0, -1.0, 1.0)
	if str(a.get("id", "")) in ["conversar", "vida"]:
		val = 0.25
	var strength := 1.0 + absf(est)
	NpcMind.remember(e, sim.day, sim.abs_min, str(a.get("id", "")), val, strength, public)
	if public and a.get("id") in _cooperation.get("incidents", []):
		_plan_support(e, senses)


# ------------------------------------------------------------------ ajuda entre colegas

func _plan_support(target: Employee, senses: Dictionary) -> void:
	# Quem só ouviu não sabe com quem foi. Uma testemunha se dispõe a procurar a
	# pessoa mais tarde, sem abandonar o que está fazendo nem reunir uma plateia.
	var best: Employee = null
	var weight := float(_cooperation.threshold)
	for id: String in senses:
		if senses[id] != "seen":
			continue
		var witness: Employee = sim.by_id.get(id)
		if witness == null or witness.status != "presente":
			continue
		var friendship := float(witness.rel(target.id).amizade) / 100.0
		var returned := not sim.social.recent_help(id, target.id, sim.day).is_empty()
		var vars := witness.vars({"amizade": friendship, "reciprocidade": float(returned)})
		var score := sim.formula(_cooperation.willingness, vars)
		NpcMind.remember(witness, sim.day, sim.abs_min, "witnessed_insult", -0.25, clampf(score, 0.1, 1.0), false, target.id)
		if score > weight and friendship > -0.25:
			best = witness
			weight = score
	if best != null:
		best.mente["check_in"] = {"other": target.id, "until": sim.abs_min + float(_cooperation.window_min)}


func prepare_decision(e: Employee) -> void:
	# Uma vez por escolha de atividade. Necessidades urgentes, saídas e conversas
	# com o chefe mantêm prioridade. Nenhum parceiro é reservado nesta etapa.
	e.mente.erase("peer_plan")
	if _individuality.prepare(sim, e):
		return
	if _cooperation.is_empty() or e.mente.has("abordagem") or e.v("bexiga") > 0.8 or e.v("fome") > 0.85:
		return
	var check_in: Dictionary = e.mente.get("check_in", {})
	if not check_in.is_empty():
		var other: Employee = sim.by_id.get(check_in.other)
		if sim.abs_min > float(check_in.until) or other == null or other.gone():
			e.mente.erase("check_in")
		elif sim.social.available(e, other, sim.abs_min):
			e.mente["peer_plan"] = {"kind": check_in.get("kind", "support"), "other": other.id, "until": check_in.until,
				"bonus": sim.formula(_cooperation.support_bonus, e.vars({}))}
			return
	if Chat.review_plan(sim, e):
		return
	if not sim._work_hours() or e.mente.get("review_day") == sim.day:
		return
	var task: Dictionary = e.mente.get("tarefa", {})
	var assigned: bool = not task.is_empty() and not task.get("feita", false)
	var vars := e.vars({"prazo": sim._pressure(), "pedido": float(assigned)})
	var need := sim.formula(_cooperation.review_need, vars)
	if need < float(_cooperation.review_threshold):
		return
	var best: Employee = null
	var weight := 0.0
	for other: Employee in sim.staff:
		var gap := other.habilidade - e.habilidade
		if gap < float(_cooperation.skill_gap) or not other.doing("trabalhar") or not sim.social.available(e, other, sim.abs_min):
			continue
		var tie := e.rel(other.id)
		if float(tie.amizade) < -25.0 or float(tie.get("confianca", 0.0)) < -25.0:
			continue
		var score := sim.formula(_cooperation.mentor, {"vantagem": gap, "respeito": float(tie.get("respeito_profissional", 0.0)) / 100.0,
			"confianca": float(tie.get("confianca", 0.0)) / 100.0, "amizade": float(tie.amizade) / 100.0,
			"empatia": other.t("empatia"), "distancia": e.pos.distance_to(other.pos)})
		if score > weight:
			best = other
			weight = score
	if best != null:
		vars["necessidade"] = need
		e.mente["peer_plan"] = {"kind": "review", "other": best.id, "until": sim.abs_min + 15.0,
			"bonus": sim.formula(_cooperation.review_bonus, vars)}


func preferred_peer(e: Employee, other: Employee) -> bool:
	return e.mente.has("peer_plan") and e.mente.peer_plan.other == other.id and float(e.mente.peer_plan.until) >= sim.abs_min


# ------------------------------------------------------------------ a cada minuto

func tick(dm: float) -> void:
	if sim.day_over:
		return
	dinner.tick()
	for e: Employee in sim.staff:
		if e.mente.has("personal_day") and not e.mente.has("casualty") and e.status in ["presente", "fora"]:
			_individuality.arrived(e)
		if not e.present() or e.status == "saindo" or e.mente.has("casualty"):
			continue
		if sim.brawls.holds(e):
			continue          # no meio de uma briga ninguém lembra da agenda
		life.tick(e, dm)
		if e.mente.has("chat_review"):
			Chat.tick(sim, e)
		if e.mente.has("world_inbox"):
			world.read_notices(e)
		if e.mente.has("dialogo"):
			Dialogue.Continuity.check_time(sim, e)
		_presence(e, dm)
		_approach_update(e, dm)
		_task_deadline(e)
		if sim.abs_min >= float(_next_scan.get(e.id, 0.0)):
			_next_scan[e.id] = sim.abs_min + 30.0 + rng.randf_range(-6.0, 6.0)
			_initiatives(e)


func _presence(e: Employee, dm: float) -> void:
	var near := sim.boss_near(e)
	var was: bool = e.mente.get("chefe_perto", false)
	e.mente["chefe_perto"] = near
	var d := (sim.boss["pos"] as Vector3).distance_to(e.pos)
	if near and not was and not e.ocupado_chefe:
		var slacking: bool = e.phase == "fazendo" and e.act.get("id") in SLACK
		if e.doing("conversar"):
			var kind: String = sim.social.active.get(e.id, {}).get("kind", "")
			slacking = slacking and e.t("disciplina") < 0.6 and kind not in ["review", "support", "welcome", "world"] and not kind.begins_with("peer_")
		if slacking:
			var p := 0.2 + e.v("medo") * 0.5 + (1.0 - e.t("orgulho")) * 0.2 + (1.0 - e.t("etica")) * 0.1
			if rng.randf() < p:
				_disguise(e)
			elif d < 3.0:
				NpcMind.remember(e, sim.day, sim.abs_min, "pego_enrolando", -0.1, 0.5)
				sim._feed("%s nem disfarçou: continuou %s com você do lado." % [e.apelido, str(e.act.get("nome", "enrolando"))], "info", e.id)
		elif e.v("medo") + (1.0 - e.t("orgulho")) * 0.25 > 0.55 and rng.randf() < 0.5:
			stats["nervosos"] += 1
			e.add("estresse", 3)
			if rng.randf() < 0.4:
				_bubble(e, "nervoso_chefe")
	# vigiado: chefe parado a poucos metros
	if near and d < 3.6 and not bool(sim.boss["moving"]) and not bool(sim.boss["talking"]) and not e.ocupado_chefe:
		var before := float(e.mente.get("vigiado", 0.0))
		var now := before + dm
		e.mente["vigiado"] = now
		if before < 2.0 and now >= 2.0:
			stats["vigiados"] += 1
		if now > 2.0:
			e.add("estresse", 0.35 * dm * (0.4 + e.v("medo") + (1.0 - e.t("disciplina")) * 0.5))
			if e.t("orgulho") > 0.6 or e.t("temperamento") > 0.6:
				e.add("simpatia", -0.12 * dm)
			if before < 5.0 and now >= 5.0:
				if e.t("orgulho") > 0.6 or e.t("temperamento") > 0.65:
					_bubble(e, "supervisionado_irritado")
					NpcMind.remember(e, sim.day, sim.abs_min, "vigiado", -0.2, 0.6)
				elif e.v("medo") > 0.5 and e.habilidade < 0.6:
					_bubble(e, "supervisionado_nervoso")
				else:
					_bubble(e, "supervisionado_ok")
	else:
		e.mente["vigiado"] = maxf(0.0, float(e.mente.get("vigiado", 0.0)) - dm * 2.0)


func _disguise(e: Employee) -> void:
	stats["disfarces"] += 1
	var was := str(e.act.get("nome", "enrolando"))
	var partner: Employee = e.partner
	var work: Dictionary = DB.activities.get("trabalhar", {})
	if work.is_empty() or not sim._available(e, work):
		_bubble(e, "disfarce")
		return
	sim._release(e)
	sim._start(e, work)
	e.mente["fingindo_ate"] = sim.abs_min + rng.randf_range(6.0, 15.0)
	_bubble(e, "disfarce")
	if partner != null and partner.present() and rng.randf() < 0.6:
		_bubble(partner, "comenta_chefe")
	if rng.randf() < 0.35:
		sim._feed("%s largou o que fazia (%s) assim que viu você." % [e.apelido, was], "info", e.id)


func _bubble(e: Employee, key: String) -> void:
	var post := NpcMind.posture(e, sim.day)
	var reg := NpcVoice.register_for(e, dialogue.company_id, post)
	var line := NpcVoice.realize(key, e, reg, dialogue._fields(e, {"alvo": "", "prazo_h": -1.0}, {}), rng, sim.boss_fem())
	if line != "":
		e.fala = line
		e.fala_ate = sim.abs_min + 5.0


# ------------------------------------------------------------------ iniciativas

func _initiatives(e: Employee) -> void:
	if e.mente.get("life_shift", {}).get("shock", false):
		return
	if e.ocupado_chefe or e.moving or e.talking or e.mente.has("abordagem") or bool(sim.boss.get("offsite", false)):
		return
	if sim._coffee_active() and sim.coffee_order.employee == e.id:
		return
	if e.doing("chorar") or e.doing("banheiro") or e.doing("visitar_rh"):
		return
	var ctx := dialogue._vars(e, IntentParser.parse(""), NpcMind.posture(e, sim.day), {}, "chefe", {})
	var reminder := Dialogue.Continuity.reminder(sim, e)
	if not reminder.is_empty() and _approach(e, reminder):
		e.mente.dialogo.appointment.notified = true
		stats["iniciativas"] += 1
		return
	var invitation := {} if e == dinner.host() and dinner.available() else sim.bonds.offer(e)
	if not invitation.is_empty() and _approach(e, invitation):
		stats["iniciativas"] += 1
		return
	var ask := _individuality.request(sim, e, ctx)
	if not ask.is_empty() and _approach(e, ask):
		_individuality.requested(sim, e)
		stats["iniciativas"] += 1
		return
	var cool: Dictionary = e.mente.get("iniciativa_ate", {})
	var chance := float(data.get("chance", 0.07))
	for it: Dictionary in data.get("iniciativas", []):
		var id := str(it["id"])
		if id == "flertar_chefe":
			continue  # As iniciativas pessoais agora exigem consentimento e opção de recusa.
		if sim.abs_min < float(cool.get(id, -1.0)):
			continue
		if sim.formula(str(it.get("quando", "1")), ctx) < 0.5:
			continue
		var w := sim.formula(str(it.get("peso", "0")), ctx)
		if w <= 0.0 or rng.randf() > w * chance * (6.0 if id == "entregar_tarefa" else 1.0):
			continue
		# Só consome a oportunidade se a iniciativa realmente começou.
		var started := _go_rh(e) if it.get("como", "") == "rh" else _approach(e, it)
		if not started:
			continue
		cool[id] = sim.abs_min + float(it.get("cooldown_h", 24)) * 60.0
		e.mente["iniciativa_ate"] = cool
		stats["iniciativas"] += 1
		return


func _go_rh(e: Employee) -> bool:
	var visit: Dictionary = DB.activities.get("visitar_rh", {})
	if visit.is_empty() or not sim._available(e, visit):
		return false
	stats["queixas_sozinhas"] += 1
	sim._release(e)
	sim._start(e, visit)
	sim._complaint(e, false)
	NpcMind.remember(e, sim.day, sim.abs_min, "foi_ao_rh", 0.1, 0.4)
	sim._feed("%s foi ao RH por conta própria. Já vinha juntando mágoa." % e.apelido, "ruim", e.id)
	return true


func _boss_available() -> bool:
	var room := sim.layout.room_at(sim.boss.pos)
	return not sim.boss.get("offsite", false) and room != "" and not OfficePerception._private_room(sim.layout, room)


func _approach(e: Employee, it: Dictionary) -> bool:
	if not _boss_available():
		return false
	var post := NpcMind.posture(e, sim.day)
	var reg := NpcVoice.register_for(e, dialogue.company_id, post)
	var line := NpcVoice.realize(str(it.get("abre", "")), e, reg, dialogue._fields(e, {"alvo": "", "prazo_h": -1.0}, {}), rng, sim.boss_fem())
	line = it.get("line", line)
	var ab := {"tipo": str(it["id"]), "tema": str(it.get("tema", "")), "texto": line, "desde": sim.abs_min, "dito": false, "tentativas": 0}
	if it.has("offer"):
		ab.offer = it.offer
	if not it.get("vai_ate", true):
		if not sim.boss_near(e) or rng.randf() < 0.5 and sim.abs_min - _last_global_talk < 20.0:
			return false
		_last_global_talk = sim.abs_min
		e.mente["abordagem"] = ab
		_say_opening(e, ab)
		return true
	e.mente["abordagem"] = ab
	sim._release(e)
	e.act = {"id": "abordar_chefe", "nome": "indo falar com você", "onde": "chefe"}
	e.last_act = "abordar_chefe"
	e.act_left = 9.0
	e.slot = {}
	sim._route(e, sim._spot_near_boss(e))
	return true


func _approach_update(e: Employee, dm: float) -> void:
	if not e.mente.has("abordagem"):
		return
	var ab: Dictionary = e.mente["abordagem"]
	if not e.doing("abordar_chefe") and not ab["dito"]:
		e.mente.erase("abordagem")     # algo interrompeu (chefe chamou, foi ao banheiro...)
		return
	if not ab["dito"] and not _boss_available():
		# O chefe mudou de andar ou entrou num atendimento reservado durante a caminhada.
		e.mente.erase("abordagem")
		if e.doing("abordar_chefe") and not e.ocupado_chefe:
			sim._decide(e)
		return
	if e.doing("abordar_chefe") and e.phase == "fazendo" and not ab["dito"]:
		var d := (sim.boss["pos"] as Vector3).distance_to(e.pos)
		var outside := d > 2.6
		if ab.has("offer"):
			outside = d > 1.8 or sim.boss.moving or sim.boss.talking or sim.layout.room_at(e.pos) != sim.layout.room_at(sim.boss.pos)
		if outside and int(ab["tentativas"]) < 2:
			ab["tentativas"] = int(ab["tentativas"]) + 1
			e.act_left = 9.0
			sim._route(e, sim._spot_near_boss(e))
			return
		if outside:
			e.mente.erase("abordagem")
			e.act_left = 0.0
			return
		var to: Vector3 = (sim.boss["pos"] as Vector3) - e.pos
		e.yaw = atan2(to.x, to.z)
		e.pose = "em_pe_falando"
		_say_opening(e, ab)
	elif ab["dito"] and sim.abs_min - float(ab["desde"]) > 10.0:
		# esperou e você não deu bola
		e.mente.erase("abordagem")
		if dialogue.conversation(e).tema == ab.tema:
			dialogue.set_topic(e, "")
		if ab["tipo"] == "entregar_tarefa":
			e.mente.erase("tarefa")
			sim._feed("%s deixou na sua mesa o que você pediu." % e.apelido, "info", e.id)
		if ab["tipo"] == "bond_offer":
			if e.doing("abordar_chefe"):
				e.act_left = 0.0
			return
		NpcMind.remember(e, sim.day, sim.abs_min, "ignorado", -0.3, 0.8)
		e.add("simpatia", -3)
		e.add("satisfacao", -2)
		if e.doing("abordar_chefe"):
			e.act_left = 0.0


func _say_opening(e: Employee, ab: Dictionary) -> void:
	ab["dito"] = true
	if ab.has("offer"):
		sim.bonds.offered(e, ab)
	ab["desde"] = sim.abs_min
	e.fala = ab["texto"]
	e.fala_ate = sim.abs_min + 8.0
	dialogue.set_topic(e, str(ab["tema"]))
	sim._feed("%s quer falar com você: “%s”" % [e.apelido, ab["texto"]], "info", e.id)
	approached.emit(e.id, str(ab["texto"]), str(ab["tipo"]))


## Você abre a conversa e a pessoa fala primeiro: puxa algo de outro dia ou comenta o momento.
func greet(id: String) -> String:
	var e: Employee = sim.by_id.get(id)
	if e == null or not e.present() or str(e.mente.get("conversa", {}).get("tema", "")) != "":
		return ""
	var line := papo.opener(e, NpcMind.posture(e, sim.day))
	if line != "":
		e.fala = line
		e.fala_ate = sim.abs_min + 6.0
	return line


func pending_approach(id: String) -> Dictionary:
	var e: Employee = sim.by_id.get(id)
	return e.mente.get("abordagem", {}) if e != null else {}


# ------------------------------------------------------------------ tarefas

func _task_deadline(e: Employee) -> void:
	var t: Dictionary = e.mente.get("tarefa", {})
	if t.is_empty() or t.get("feita", false) or t.get("atrasada", false):
		return
	var now_h := sim.hour + (sim.day - int(t["dia"])) * 24.0
	if now_h > float(t["prazo_h"]):
		t["atrasada"] = true
		NpcMind.remember(e, sim.day, sim.abs_min, "atrasou_tarefa", 0.0, 0.3)
		sim._feed("%s não entregou no prazo: %s." % [e.apelido, t["desc"]], "ruim", e.id)


func _give_task(e: Employee, p: Dictionary, negotiated: bool) -> void:
	var norm: String = p["norm"]
	var desc := _task_desc(str(p["texto"]))
	# tamanho em horas de trabalho de uma pessoa média, convertido para pontos
	var hours := 1.5
	for k: String in ["relatorio", "apresentacao", "proposta", "planilha", "peticao", "campanha", "contrato"]:
		if norm.contains(k):
			hours = 2.5
	if norm.contains("rapid") or norm.contains("so um") or norm.contains("email") or norm.contains("ligar") or norm.contains("liga "):
		hours = 0.6
	var rate := float(DB.cfg("trabalho.pontos_minuto", 0.02)) * float(sim.company.get("ritmo", 1.0)) * 0.75
	var size := hours * 60.0 * rate
	var prazo := float(p["prazo_h"])
	if prazo < 0.0:
		prazo = minf(sim.hour + 4.0, 18.0) if sim.hour < 16.0 else 36.0
	if negotiated:
		prazo = maxf(prazo + 2.5, 33.0 if prazo >= 24.0 else prazo + 2.5)
	e.mente["tarefa"] = {"desc": desc, "pontos": size, "feito": 0.0, "dia": sim.day, "prazo_h": prazo, "feita": false, "atrasada": false}
	if e.mente.has("dialogo"):
		e.mente.dialogo.topic = "task"
	stats["tarefas"] += 1
	sim._feed("%s ficou com: %s (prazo %s)." % [e.apelido, desc, Dialogue._fmt_h(prazo)], "info", e.id)


static func _task_desc(text: String) -> String:
	var t := text.strip_edges().trim_suffix(".").trim_suffix("!")
	var lower := t.to_lower()
	for k: String in ["preciso que você ", "quero que você ", "preciso que vc ", "quero que vc ", "você pode ", "vc pode ", "pode "]:
		var i := lower.find(k)
		if i >= 0:
			t = t.substr(i + k.length())
			break
	for v: String in ["faça ", "faz ", "fazer ", "prepare ", "prepara ", "monte ", "monta ", "cuide ", "cuida ", "me "]:
		if t.to_lower().begins_with(v):
			t = t.substr(v.length())
	var cut := t.to_lower().find(" até ")
	if cut > 8:
		t = t.substr(0, cut)
	if t.length() > 60:
		t = t.substr(0, 57) + "..."
	return t


# ------------------------------------------------------------------ conversa com o chefe

func _bond_reply(e: Employee, action: String) -> Dictionary:
	if (sim.boss.pos as Vector3).distance_to(e.pos) > 2.75 or sim.boss.get("offsite", false) or e.idade < 22:
		return {"fala": "", "erro": "aproxime-se antes de conversar"}
	var task := {}
	var result := sim.bonds.respond(e, action, task)
	if task.has("depois"):
		_chat_after[e.id] = task.depois
	sim._say(e, result.fala)
	return result


func chat(id: String, typed: String) -> Dictionary:
	## Uma fala do jogador para a pessoa. Aplica efeitos e consequências na hora.
	var e: Employee = sim.by_id.get(id)
	if e == null or not e.present() or e.mente.has("casualty"):
		return {"fala": "", "erro": "não está aqui"}
	stats["conversas"] += 1
	var before := Chat.snapshot(sim, e)
	var result := _respond(e, typed)
	Chat.finish(sim, e, before, result)
	return result


func _respond(e: Employee, typed: String) -> Dictionary:
	var id := e.id
	var tale := _tell_tale(e, typed)
	if not tale.is_empty():
		return tale
	typed = papo.resolve(e, typed)
	var topic: String = e.mente.get("conversa", {}).get("tema", "")
	var parsed := Chat.prepare(sim, e, typed) if topic == "" else {}
	var eating: bool = dinner.explicit(e, typed)
	var free := {} if eating else papo.plan(e, typed, NpcMind.posture(e, sim.day), parsed)
	var social_action := "" if eating or (not parsed.is_empty() and Chat.intercept(parsed)) else sim.bonds.chat_action(e, typed)
	if social_action in ["flertar", "sair_junto"] and free.get("act", "") != "flerte" and (_score(parsed) < 2.0 or free.get("act", "") == "comparacao"):
		social_action = ""      # "pode levar cerveja?" não é um convite para sair
	if social_action == "clarify" and free.has("ordem") and _certain(free, parsed, topic):
		social_action = ""      # "vem comigo" é um pedido, não um convite
	if social_action == "flertar" and e.recusou and int(free.get("nivel", 9)) == 1 and free.act == "flerte" and int(FreeTalk.memo(e).get("foras", 0)) < 2:
		return _free_reply(e, typed, free, parsed)      # comentário leve depois do não: corta, sem queixa
	if social_action != "":
		var bond := _bond_reply(e, social_action)
		_warm_line(e, bond, free)
		return bond
	if free.has("rewrite"):
		# Pedido que o jogo já sabe atender, dito de outro jeito.
		typed = free.rewrite
		parsed = Chat.prepare(sim, e, typed) if topic == "" else {}
	elif _certain(free, parsed, topic):
		return _free_reply(e, typed, free, parsed)
	# Primeiro o que depende de memória e contexto (enredo, agenda, desabafo). Depois o papo livre.
	if parsed.is_empty():
		parsed = IntentParser.parse(typed, sim.staff, topic, e.id)
	var found := dialogue.known(e, parsed)
	var lost: bool = found.get("id", "") == "clarify"
	if (lost or found.is_empty()) and _takes(e, topic, parsed, free, lost) or found.get("id", "") == "life_private" and str(parsed.get("vida", "")) in ["time", "comida", "musica", "hobby", "cafe", "filme"] and free.get("line", "") != "" and free.sure >= 0.5 or found.get("id", "") == "life_private" and free.get("sobre_mim", false):
		return _free_reply(e, typed, free, parsed)
	var mine := FreeTalk.memo(e)
	mine.vez = 0
	mine.ask = {}
	mine.dia = sim.day
	mine.turnos = int(mine.turnos) + 1
	if parsed.get("alvo", "") != "" and parsed.alvo != e.id:
		mine.alvo = parsed.alvo
		mine.alvo_em = mine.turnos
	var res := dialogue.talk(e, typed, "chefe", {}, parsed, found)
	mine.porque = papo.reason(e, str(res.get("ato", "")) + " " + str(res.get("intencao", "")))
	# Uma intenção antiga durante outro assunto não pode pular a escolha pessoal.
	if res.consequencia in ["caso", "encontro", "reservado"] and (not e.caso or not sim.bonds.willing(e)):
		return _bond_reply(e, "couple_check" if e.caso else "clarify")
	if e.mente.get("abordagem", {}).get("tipo") in ["retorno", "pedir_aumento"] and res.tema == "":
		e.mente.erase("abordagem")
		if e.doing("abordar_chefe"):
			e.act_left = 0.0
	var acao: String = res["acao"]
	var conseq: String = res["consequencia"]
	var task := {"acao": acao, "alvo": id}
	var top: Variant = sim.log[0] if not sim.log.is_empty() else null
	e.fala = ""
	var a: Dictionary = DB.boss_actions.get(acao, {})
	if not a.is_empty() and _can(e, a):
		var ov := {"efeitos": res["efeitos"], "fala_texto": res["fala"], "consequencia": conseq if conseq in SIM_CONSEQ else "",
			"texto": str(res["texto"]) if str(res["texto"]) != "" else _feed_text(e, a, res)}
		sim.apply_boss_action(e, a, task, ov)
		if res["extra_acao"] != "":
			var xa: Dictionary = DB.boss_actions.get(res["extra_acao"], {})
			if not xa.is_empty():
				sim.apply_boss_action(e, xa, task, {"silencioso": true})
	else:
		for k: String in res["efeitos"]:
			e.add(k, float(res["efeitos"][k]))
		if conseq in SIM_CONSEQ:
			sim._consequence(e, conseq, task, {"nome": "a conversa", "id": res["intencao"]})
		if res["texto"] != "":
			sim._feed(OfficeSim.gtext(str(res["texto"]).replace("{nome}", e.apelido), e.sexo == "f"), "info", e.id)
		var val := _intent_valence(res)
		if val != 0.0:
			NpcMind.remember(e, sim.day, sim.abs_min, res["intencao"], val, 0.7, res["publico"])
	if not conseq in SIM_CONSEQ:
		_consequence(e, conseq, res, task)
	if task.has("depois"):
		_chat_after[id] = task["depois"]
	# o que a pessoa contou de fato (fofoca, capítulo da história, vida pessoal) entra na fala
	var said := str(res["fala"])
	if e.fala != "" and e.fala != said and not said.contains(e.fala):
		said += " " + e.fala
	for entry: Dictionary in sim.log:
		if top != null and entry == top:
			break
		var txt := str(entry["texto"])
		match str(entry["tipo"]):
			"segredo":
				said += " " + txt.substr(txt.find(": ") + 2) if txt.find(": ") > 0 else ""
			"historia":
				said += " (" + txt.substr(txt.find("contou: ") + 8) + ")" if txt.find("contou: ") > 0 else ""
	res["fala"] = said.strip_edges()
	e.fala = res["fala"]
	e.fala_ate = sim.abs_min + 6.0
	sim.boss["fala"] = typed.substr(0, 120)
	sim.boss["fala_ate"] = sim.abs_min + 4.0
	return res


## Assuntos em que o papo livre não tem dúvida: um acontecimento contado, uma conta, uma ordem com
## tarefa, uma hipótese, paquera ou palavrão. Passam na frente de tudo.
func _certain(r: Dictionary, p: Dictionary, topic := "") -> bool:
	if r.is_empty() or str(r.line) == "":
		return false
	if r.get("hot", false):
		return p.get("chat_guard", "") == "" or r.has("xingado")
	if r.act.begins_with("intriga_") or r.act.begins_with("destino_"):
		return true
	var past: bool = r.act.begins_with("relato_") and r.get("sobre_mim", false) and not r.get("dirigida", true)      # "eu fui demitido do meu primeiro emprego"
	if p.get("chat_guard", "") != "" and not past or r.sure < 0.95 or r.act == "relato_prometi" or topic in ["demissao", "entrevista", "tarefa"]:
		return false
	if p.get("intencao", "") in GRAVE and _score(p) >= 2.0 and r.get("dirigida", true) and not r.get("terceiro", false) and not r.get("sobre_mim", false):
		return false      # "senta aí. você está demitido": a segunda frase decide
	if p.get("intencao", "") == "pedir_desculpa" and _score(p) >= 2.0:
		return false
	return r.has("ordem") and r.ordem != "piada" or r.act.begins_with("relato_") or r.act in ["conta", "cultura", "hipotese", "prefere", "mais", "assedio", "recusa_etica", "decisao", "conselho", "segredo", "feedback", "filosofia", "te_pago", "eu_mesmo", "comparacao", "sabia", "acha", "silencio", "eu_pago", "juro"] or r.act.begins_with("segue_")


## O papo livre responde quando as regras não sabem, ou quando a frase não é com a pessoa.
func _takes(e: Employee, topic: String, p: Dictionary, r: Dictionary, lost := true) -> bool:
	if r.is_empty() or str(r.line) == "" or topic in ["demissao", "entrevista", "tarefa"]:
		return false
	if r.act in REPLIES and int(FreeTalk.memo(e).vez) == 0 and not lost and not r.act in ["aceno", "brincadeira", "porque", "confirma", "como_assim"]:
		return false
	var intent: String = p.intencao
	if intent == "despedir" and r.sure >= 0.6 and typed_words(p) > 3:
		intent = "nada"      # "ele falou mal de você" não é tchau
	if intent in ["aceitar", "recusar"] and typed_words(p) > 4 and _score(p) < 1.7:
		intent = "nada"      # um "não" no meio de uma frase longa não é resposta
	if topic != "":
		return intent in ["nada", "conversar"] and r.sure >= 0.8 and not r.act in REPLIES
	if r.act in REPLIES and intent in ["aceitar", "recusar", "nada"]:
		return true
	if intent in ["sair_junto", "flertar", "convidar_reservado"] and _score(p) < 2.0 and r.act != "flerte":
		return r.sure >= 0.5      # "pode levar cerveja?" não é convite para sair
	if intent in RULED:
		# Intenção clara com a pessoa é das regras, a não ser que a frase conte algo de outra gente.
		if _score(p) >= 2.0 and not r.get("terceiro", false):
			return false
		return not r.get("dirigida", true) and r.sure >= 0.6
	return r.sure >= float(SURE.get(intent, 0.6))


static func typed_words(p: Dictionary) -> int:
	return str(p.get("norm", "")).split(" ", false).size()


static func _score(p: Dictionary) -> float:
	var rank: Array = p.get("ranking", [])
	return float(rank[0][0]) if not rank.is_empty() else 0.0


## O vínculo já decidiu e registrou; a fala vem no tom do que o jogador disse.
func _warm_line(e: Employee, bond: Dictionary, free: Dictionary) -> void:
	if free.get("act", "") != "flerte" or bond.has("erro"):
		return
	var key: String = BOND_LINE.get(bond.ato, "")
	var line: String = papo.hot(e, "paquera", key, NpcMind.posture(e, sim.day)) if key != "" else str(bond.fala)
	var said := free.duplicate()
	said.merge({"line": line, "heat": free.get("heat", 0.0) if bond.ato in ["yes", "date", "stay", "unsure"] else 0.0}, true)
	papo.commit(e, said)
	bond.fala = line
	bond.merge({"emo": free.emo, "gesto": free.get("gesto", ""), "sug": []})
	sim._say(e, line)


## Alguém veio dedurar um colega: você ouve ou corta.
func _tell_tale(e: Employee, typed: String) -> Dictionary:
	var ab: Dictionary = e.mente.get("abordagem", {})
	if ab.get("tipo", "") != "dedurar" or not ab.has("boato"):
		return {}
	var r := sim.rumors.by_id(int(ab.boato))
	e.mente.erase("abordagem")
	dialogue.set_topic(e, "")
	if e.doing("abordar_chefe"):
		e.act_left = minf(e.act_left, 4.0)
	if r.is_empty():
		return {}
	var norm := " " + Language.strip(typed) + " "
	var post := NpcMind.posture(e, sim.day)
	var words: Dictionary = sim.rumors.data.dedura
	for no: String in ["nao quero saber", "nao me conta", "agora nao", "nao conta", "deixa pra la", "para de fofoca", "nao gosto de fofoca", "nao me interessa", "volta pro trabalho", "volta a trabalhar", "cuida da sua vida", "sai daqui", "nao precisa"]:
		if (" " + no + " ") in norm:
			e.add("respeito", 3)
			e.add("simpatia", -3)
			return _free_reply(e, typed, {"act": "dedura_nao", "sure": 1.0, "line": papo.polish(papo.choose(words.nega, e, post, "dedura_nega"), e), "emo": "surpresa"}, {})
	var line := sim.rumors.boss_line(e, r) + " " + str(papo.choose(words.depois, e, post, "dedura_depois"))
	return _free_reply(e, typed, {"act": "dedura", "sure": 1.0, "line": papo.polish(line, e), "emo": "preocupada", "boato_dito": r.id, "alvo": r.sobre if sim.by_id.has(r.sobre) else "", "ef": {"simpatia": 3}, "porque": "alguém tinha que te contar"}, {})


func _free_reply(e: Employee, typed: String, r: Dictionary, p: Dictionary) -> Dictionary:
	var post := NpcMind.posture(e, sim.day)
	var task := {"acao": "", "alvo": e.id}
	var top: Variant = sim.log[0] if not sim.log.is_empty() else null
	papo.commit(e, r)
	if e.mente.has("dialogo"):
		e.mente.dialogo.question = ""
	var out := {"fala": r.line, "ato": r.act, "intencao": "nada" if r.act == "sem_sentido" else "papo", "acao": "", "consequencia": "", "efeitos": r.get("ef", {}), "texto": "", "tema": dialogue.conversation(e).tema,
		"fim": bool(r.get("fim", false)), "publico": bool(p.get("grito", false)), "parse": p, "postura": post, "registro": "pessoal", "extra_acao": "",
		"livre": true, "emo": str(r.emo), "gesto": str(r.get("gesto", "")), "sug": r.get("sug", [])}
	var valence := 0.12 if r.emo in FreeTalk.POSITIVE else 0.0
	if r.has("xingado"):
		out.intencao = "xingar"
		valence = 0.0
		if r.xingado == "brinca":
			e.add("humor", 3)      # entre amigos, palavrão é carinho
		else:
			out.acao = "xingar"
			out.consequencia = INSULT.get(r.xingado, "")
			var level := int(r.nivel)
			sim.apply_boss_action(e, DB.boss_actions.xingar, task, {"efeitos": {"estresse": 3 * (level - 1), "respeito": -3 * (level - 1)}, "fala_texto": r.line, "consequencia": out.consequencia, "texto": "Você xingou {nome}."})
	elif r.act == "flerte":
		out.intencao = "flertar"
		valence = 0.0
		_flirt_outcome(e, r, out, task)
	elif r.get("assedio", false):
		sim.bonds._harassment(e, task)
		out.consequencia = "assedio"
		out.intencao = "assedio"
	if r.get("corte", false) and int(FreeTalk.memo(e).cortes) == 3:
		sim._complaint(e, false)
		out.fala += " " + papo.hot(e, "xingar", "rh", post)
	if r.get("stop", false):
		sim.errands.drop(e)
	if r.has("job"):
		_errand(e, r, out)
	if r.get("fight", "") == Brawls.BOSS:
		sim.brawls.simmer(e, true)
	elif r.get("fight", "") != "":
		_sic_after[e.id] = r.fight
	if float(r.get("dinheiro", 0.0)) > 0.0:
		out.fala = _pay(e, minf(float(r.dinheiro), 20000.0), post)
	if valence > 0.0 and NpcMind.count(e, "papo", sim.day, 0) < 3:
		NpcMind.remember(e, sim.day, sim.abs_min, "papo", valence, 0.4)
	if task.has("depois"):
		_chat_after[e.id] = task.depois
	if r.get("gesto", "") != "" and top != null:
		out.gesto = r.gesto
	e.fala = out.fala
	e.fala_ate = sim.abs_min + 6.0
	sim.boss["fala"] = typed.substr(0, 120)
	sim.boss["fala_ate"] = sim.abs_min + 4.0
	return out


func _flirt_outcome(e: Employee, r: Dictionary, out: Dictionary, task: Dictionary) -> void:
	match str(r.get("bond", "")):
		"flertar", "sair_junto", "insist":
			var got := sim.bonds.respond(e, r.bond, task)
			out.ato = got.ato
			out.consequencia = got.consequencia
			var key: String = BOND_LINE.get(got.ato, "")
			if key != "" and r.react in ["corresponde", "limite", "comprometido", "ja_disse"]:
				out.fala = papo.hot(e, "paquera", key, out.postura)
		"boundary":
			sim.bonds._stage(e, "boundary")
			sim.bonds._record(e, "no", "boundary")
			NpcMind.remember(e, sim.day, sim.abs_min, "passou_do_ponto", -0.5, 1.0)
			out.ato = "no"
		"harass":
			sim.bonds._harassment(e, task)
			out.ato = "harass"
			out.consequencia = "assedio"
	if r.get("scene", "") != "" and not e.recusou:
		_private_scene(e, "beijo" if r.scene == "beijo" else "")
		out.consequencia = "reservado"


func _errand(e: Employee, r: Dictionary, out: Dictionary) -> void:
	var why := sim.errands.give(e, r.job)
	if why == "":
		out.intencao = "pedido"
		return
	var lines: Dictionary = sim.errands.data
	out.fala = papo.polish(papo.choose(lines.sem_caixa if why == "caixa" else lines.ocupado, e, out.postura, "falha_" + why), e)
	out.gesto = ""


## "Te dou 200 reais": sai do caixa, anima, e tem limite para não virar suborno.
func _pay(e: Employee, value: float, post: Dictionary) -> String:
	var lines: Dictionary = sim.errands.data
	var x := {"dinheiro": "R$ " + str(int(value))}
	var pick := func(key: String) -> String: return papo.polish(FreeTalk.fill(papo.choose(lines[key], e, post, key), x), e)
	if sim.money < value:
		return pick.call("grana_nao")
	if int(e.mente.get("grana_dia", -1)) == sim.day:
		return pick.call("grana_ja")
	e.mente.grana_dia = sim.day
	sim.money -= value
	sim.report["custos"] = float(sim.report.get("custos", 0.0)) + value
	var gain := clampf(value / maxf(800.0, e.salario) * 60.0, 1.0, 14.0)
	for k: String in ["humor", "satisfacao", "simpatia"]:
		e.add(k, gain)
	NpcMind.remember(e, sim.day, sim.abs_min, "dar_bonus", 0.5, 0.8)
	sim._feed("Você deu %s do caixa para %s." % [x.dinheiro, e.apelido], "bom", e.id)
	return pick.call("grana_dada")


## Um recado do chefe chega pela boca de um colega. A pessoa responde e guarda o que ouviu.
func hear(o: Employee, said: String, _from: Employee) -> String:
	var post := NpcMind.posture(o, sim.day)
	var lines: Dictionary = sim.errands.data
	var p := IntentParser.parse(said, sim.staff, "", o.id)
	var kind := ""
	if p.intencao == "demitir" or "demitid" in p.norm or "rua" in p.norm and "vai" in p.norm:
		kind = "demissao"
		o.add("estresse", 12)
		o.add("satisfacao", -8)
	elif p.intencao in ["elogiar", "elogiar_publico", "agradecer", "promover", "dar_aumento", "dar_bonus"]:
		kind = "elogio"
		o.add("humor", 5)
		o.add("simpatia", 2)
	elif p.intencao in ["xingar", "humilhar", "ameacar", "cobrar", "mandar_trabalhar"] or p.grosseria >= 1.0:
		kind = "bronca"
		o.add("humor", -6)
		o.add("simpatia", -5)
		o.add("estresse", 5)
	elif p.intencao in ["flertar", "sair_junto", "convidar_reservado"] or p.explicito >= 1.0:
		kind = "paquera"
		o.add("simpatia", -2)
	if kind != "":
		NpcMind.remember(o, sim.day, sim.abs_min, "recado_" + kind, 0.3 if kind == "elogio" else -0.4, 0.7)
		return papo.polish(papo.choose(lines["recado_" + kind], o, post, "recado_" + kind), o)
	var r := papo.plan(o, said, post, {})
	if r.is_empty() or r.get("line", "") == "" or r.has("rewrite") or r.get("hot", false):
		return papo.polish(papo.choose(lines.recado_ok, o, post, "recado_ok"), o)
	papo.commit(o, r)
	if r.has("job"):
		sim.errands.give(o, r.job)
	return r.line


func end_chat(id: String) -> void:
	## Chamado quando a janela de conversa fecha: a pessoa segue o que ficou combinado.
	var e: Employee = sim.by_id.get(id)
	if e == null:
		return
	e.mente.erase("abordagem")
	var c := dialogue.conversation(e)
	if e.mente.has("dialogo"):
		e.mente.dialogo.question = ""
	if str(c["tema"]).begins_with("abordagem") or c["tema"] == "demissao":
		if c["tema"] == "demissao" and not e.gone():
			# Fechar a janela não confirma uma demissão.
			NpcMind.remember(e, sim.day, sim.abs_min, "quase_demitido", -0.6, 1.4)
		c["tema"] = ""
	c["turnos"] = 0
	if e.gone():
		_chat_after.erase(id)
		return
	if _sic_after.has(id):
		var foe: Employee = sim.by_id.get(_sic_after[id])
		_sic_after.erase(id)
		if foe != null:
			sim.brawls.provoke(e, foe, "mandado", 0.4)
	var after := str(_chat_after.get(id, ""))
	_chat_after.erase(id)
	if after != "" and (sim.boss["task"] as Dictionary).is_empty():
		# o mesmo caminho de quando o chefe termina uma ação: chorar, ir embora, voltar a trabalhar...
		e.ocupado_chefe = true
		sim.boss["task"] = {"alvo": id, "depois": after, "ate": sim.abs_min + 0.5}


func _can(e: Employee, a: Dictionary) -> bool:
	if a.has("requer") and sim.formula(str(a["requer"]), sim._ctx(e)) < 0.5:
		return false
	if float(a.get("dinheiro", 0)) < 0 and sim.money + float(a["dinheiro"]) < 0:
		return false
	return true


func _feed_text(e: Employee, a: Dictionary, res: Dictionary) -> String:
	return "%s com %s: %s." % [str(a.get("nome", "")), e.apelido, str(res["ato"]).replace("_", " ")]


static func _intent_valence(res: Dictionary) -> float:
	match str(res["intencao"]):
		"elogiar", "agradecer", "consolar", "pedir_desculpa", "dar_bonus", "dar_aumento", "promover":
			return 0.5
		"cumprimentar", "perguntar_estado", "conversar", "piada":
			return 0.15
		"xingar", "humilhar", "preconceito", "explicito":
			return -1.0
		"cobrar", "mandar_trabalhar", "ameacar":
			return -0.4
	return 0.0


func _consequence(e: Employee, c: String, res: Dictionary, task: Dictionary) -> void:
	match c:
		"personal_yes", "personal_no":
			_individuality.respond(sim, e, c == "personal_yes")
		"tarefa":
			_give_task(e, res["parse"], false)
		"tarefa_negociada":
			_give_task(e, res["parse"], true)
		"recusa_tarefa":
			NpcMind.remember(e, sim.day, sim.abs_min, "recusou_tarefa", 0.0, 0.5)
			sim._feed("%s se recusou a pegar a tarefa." % e.apelido, "ruim", e.id)
		"refazer_tarefa":
			var t: Dictionary = e.mente.get("tarefa", {})
			if not t.is_empty():
				t["feita"] = false
				t["pontos"] = float(t["pontos"]) * 1.4
		"perdoa":
			NpcMind.remember(e, sim.day, sim.abs_min, "desculpa", 0.9, 1.6)
		"perdoa_parcial":
			NpcMind.remember(e, sim.day, sim.abs_min, "desculpa", 0.5, 0.8)
		"ideia":
			e.acelera_ate = sim.abs_min + 90.0
			sim._feed("%s deu uma ideia boa para a empresa." % e.apelido, "bom", e.id)
		"ajuda":
			e.habilidade = minf(0.95, e.habilidade + 0.01)
			e.acelera_ate = sim.abs_min + 60.0
		"discriminacao":
			sim._complaint(e, false)
			sim._lawsuit(e, "discriminação", DB.cfg("rh.multa_assedio", [60000, 180000]))
			for o: Employee in sim.active_staff():
				if o != e and o.pos.distance_to(e.pos) < 10.0:
					o.add("respeito", -10)
					o.add("simpatia", -8)
		"fofoca_alvo":
			var alvo: String = res["parse"]["alvo"]
			var o: Employee = sim.by_id.get(alvo)
			if o != null:
				for sd: Dictionary in o.segredos:
					if not str(sd["id"]) in o.segredos_conhecidos:
						o.segredos_conhecidos.append(str(sd["id"]))
						sim._feed("%s contou sobre %s: %s" % [e.apelido, o.apelido, sd.get("texto", "")], "segredo", o.id)
						e.add_rel(o.id, "amizade", -5)
						break
		"levou_fora":
			e.atracao_chefe = clampf(e.atracao_chefe - 0.2, 0.0, 1.0)
			NpcMind.remember(e, sim.day, sim.abs_min, "levou_fora", -0.3, 0.8)
		"fim_abordagem":
			if (e.mente.get("tarefa", {}) as Dictionary).get("feita", false):
				e.mente.erase("tarefa")
			e.mente.erase("abordagem")
			if e.doing("abordar_chefe"):
				e.act_left = 0.0
		"demissao_inicio":
			sim._feed("Você chamou %s para conversar sobre a demissão." % e.apelido, "ruim", e.id)
		"demite":
			_do_fire(e, false)
		"demite_processo":
			_do_fire(e, true)
		"desiste_demissao":
			NpcMind.remember(e, sim.day, sim.abs_min, "quase_demitido", -0.6, 1.4)
			sim._feed("Você voltou atrás na demissão de %s. O susto ficou." % e.apelido, "info", e.id)
		"reservado":
			_private_scene(e)


func _do_fire(e: Employee, lawsuit: bool, use_cause := true) -> void:
	if e.gone():
		return
	var conv := dialogue.conversation(e)
	conv["tema"] = ""
	var post := NpcMind.posture(e, sim.day)
	# quem sai humilhado ou com raiva processa mais
	var risk := 0.1 + float(post["raiva"]) * 0.5 + float(post["humilhado"]) * 0.6 + e.queixas * 0.15 + e.t("etica") * 0.1
	sim._fire(e, true, use_cause)
	if lawsuit or rng.randf() < risk * 0.5:
		sim._lawsuit(e, "demissão" + (" após assédio" if e.assedio > 0 else ""), DB.cfg("rh.custo_processo", [35000, 120000]))
		lawsuit = true
	fired.emit(e.id, lawsuit)


# ------------------------------------------------------------------ romance e flagras

func _private_scene(e: Employee, kind := "") -> void:
	## Beijo e amasso consentidos num lugar reservado. A tela corta; quem passa pode flagrar.
	var place := "almoxarifado" if not sim.layout.slots_by_tag("almoxarifado").is_empty() else "sala do chefe"
	if kind != "":
		place = kind
	else:
		e.caso = true
		e.encontros += 1
	e.atracao_chefe = clampf(e.atracao_chefe + 0.05, 0.0, 1.0)
	NpcMind.remember(e, sim.day, sim.abs_min, "reservado", 0.8, 1.2)
	private_scene.emit(e.id, place)
	var present := 0
	for o: Employee in sim.active_staff():
		if o.present():
			present += 1
	var risk := clampf(0.08 + present * 0.012 + (0.1 if place == "sala do chefe" else 0.0) - (0.15 if sim._lunch() else 0.0), 0.03, 0.6)
	if rng.randf() < risk:
		var cands: Array[Employee] = []
		for o: Employee in sim.active_staff():
			if o != e and o.present() and not o.ocupado_chefe:
				cands.append(o)
		if not cands.is_empty():
			var w: Employee = cands[rng.randi() % cands.size()]
			_caught(w, "reservado", e)


func boss_private_moment(blinds_closed: bool, door_closed: bool) -> void:
	## Gancho para a gag do chefe sozinho na sala (sistema de interação do agente 1). Nada é
	## mostrado: só a chance de alguém bater, entrar ou ver pelo vidro, e a fofoca que vem depois.
	var risk := 0.04 + (0.0 if blinds_closed else 0.35) + (0.0 if door_closed else 0.2)
	if rng.randf() >= risk:
		return
	var best: Employee = null
	var bd := INF
	for o: Employee in sim.active_staff():
		if not o.present():
			continue
		var d := o.pos.distance_to(sim.boss["pos"])
		if d < bd:
			bd = d
			best = o
	if best != null and bd < 14.0:
		_caught(best, "privado", null)


func _caught(w: Employee, what: String, with_e: Employee) -> void:
	stats["flagras"] += 1
	_bubble(w, "flagra_reservado" if what == "reservado" else "flagra_privado")
	NpcMind.remember(w, sim.day, sim.abs_min, "flagra_" + what, -0.3, 1.0)
	w.add("respeito", -12)
	caught.emit(w.id, what)
	var about := with_e.apelido if with_e != null else ""
	sim._feed("%s flagrou %s." % [w.apelido, "você com " + about if with_e != null else "você num momento constrangedor"], "ruim", w.id)
	if with_e != null:
		sim.rumors.start("chefe_beijo", with_e.id, {"forca": 1.0, "sabem": [w.id]})
	# a fofoca corre: amigos de quem viu ficam sabendo
	for o: Employee in sim.active_staff():
		if o == w or o == with_e:
			continue
		if float(w.rel(o.id)["amizade"]) > 15.0 or w.t("sociabilidade") > 0.7:
			o.add("respeito", -5)
			o.lembrar(sim.day, ("Soube do seu caso com %s." % about) if with_e != null else "Ouviu uma história constrangedora sobre você.")
			# ciúme: quem gosta de você ou de quem estava com você
			if with_e != null and (o.atracao_chefe > 0.55 or float(o.rel(with_e.id)["atracao"]) > 45.0):
				o.add("humor", -12)
				o.add("simpatia", -10)
				o.add_rel(with_e.id, "amizade", -20)
				_bubble(o, "ciume")
	if w.t("etica") > 0.65 and rng.randf() < 0.5:
		sim._complaint(w, false)


# ------------------------------------------------------------------ candidatos e entrevista

func candidates(n: int) -> Array:
	## Fichas de candidatos para uma vaga (dicionários no formato do elenco). A estrutura de
	## vagas e contratação (agente 1) recebe a ficha de quem aceitou em Interview.result.
	var gen := StaffGen.new()
	gen.rng.seed = rng.randi()
	var out := gen.generate(sim.company, n, [""], sim.staff)
	for d: Dictionary in out:
		d["mesa"] = ""
		d["candidato"] = true
	return out


func interview(candidate: Dictionary) -> Interview:
	var iv := Interview.new()
	iv.setup(self, candidate)
	return iv


static func _chefia(e: Employee) -> bool:
	var c := e.cargo.to_lower()
	return c.contains("gerente") or c.contains("sóci") or c.contains("diretor") or c.contains("coorden") or c.contains("supervis")
