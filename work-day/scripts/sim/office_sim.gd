class_name OfficeSim
extends RefCounted
## O escritório funcionando, sem tela: relógio, chegadas e saídas, cada funcionário decidindo o
## que fazer pela personalidade e pelo estado, andando pela grade do OfficeLayout, produzindo
## pontos para os projetos, reagindo ao chefe, eventos com escolhas, dinheiro e o fechamento do
## dia. O Game desenha e o HUD mostra; testes rodam isto headless (tools/sim_test.gd).

signal chat_reached(id: String)
signal staff_left(id: String)
signal feed(text: String, kind: String, who: String)
signal event_ready(ev: Dictionary)
signal day_ended(report: Dictionary)
signal chapter_revealed(who: String, text: String)

const RUN_MULTIPLIER := 2.15
const SNEAK_MULTIPLIER := 0.62
const WALK := 2.0              # metros por minuto de jogo
const TALK_DIST := 0.85

var layout: OfficeLayout
var company: Dictionary = {}
var rng := RandomNumberGenerator.new()
var staff: Array[Employee] = []
var by_id: Dictionary = {}
var day := 1
var hour := 7.5
var abs_min := 0.0
var money := 0.0
var projects: Array = []
var _project_serial := 0
var estilo := 0.0              # -100 tirano ... +100 chefe que todo mundo quer
var reputacao := 50.0          # nome da empresa no mercado
var reserved: Dictionary = {}  # índice da vaga -> id
var pending_event: Dictionary = {}
var ev_cool: Dictionary = {}
var _event_rng := RandomNumberGenerator.new()
var _event_originals: Array[Dictionary] = []
var _event_social: Array[Dictionary] = []
var _social_event_day := -1
var _checks_deferred_offsite := false
const SOCIAL_EVENT_CHECK_CHANCE := 0.12
var processos: Array = []
var report: Dictionary = {}
var day_over := false
var boss: Dictionary = {}
var log: Array = []            # [{dia, hora, texto, tipo, quem}]

var _acts: Array = []
var _next_check := 0.0
var _expr_cache: Dictionary = {}
var _cfg_t: Dictionary = {}
var _arrived_today: Dictionary = {}
var _departed_today: Dictionary = {}
var hr := HrSystem.new()
var social := OfficeSocial.new()
var visit := preload("res://scripts/sim/office_visit.gd").new()
var response := preload("res://scripts/sim/incident_response.gd").new()
var improv := preload("res://scripts/sim/improv.gd").new()
var confrontation := preload("res://scripts/sim/confrontation.gd").new()
var climate := preload("res://scripts/sim/office_climate.gd").new()
var lounge := preload("res://scripts/sim/lounge.gd").new()
var breaks := preload("res://scripts/sim/office_breaks.gd").new()
var bonds := preload("res://scripts/sim/workplace_bonds.gd").new()
var agency_flow := preload("res://scripts/sim/office_agency_flow.gd").new()   # etapas e delegação dos projetos
var free := preload("res://scripts/sim/free_actions.gd").new()               # o chefe faz o que quiser
var goals := preload("res://scripts/sim/daily_goals.gd").new()               # metas do dia e nível de caos
var errands := Errands.new()   # o que foi pedido em conversa e a pessoa levantou para fazer
var brawls := Brawls.new()     # discussão, empurrão e briga entre colegas (e contra a chefia)
var rumors := Rumors.new()     # o que o andar comenta e quem já sabe
var pcs := Computers.new()     # o que cada um faz de verdade no computador da firma
var persistent := false       # campanha de verdade (o jogo), não uma simulação de teste
var restored := false
var perception := OfficePerception.new()
var ai := NpcAI.new()          # cérebro e fala dos NPCs (scripts/ai)
var coffee_order: Dictionary = {}
var _coffee_serial := 0
const COFFEE_ACTIVE := ["solicitado", "aceito", "aguardando", "preparando", "retornando"]
const COFFEE_WALK_TO := "favor_preparar_cafe"
const COFFEE_CARRY := "favor_levar_cafe"
const COFFEE_REACH := 1.65


# ------------------------------------------------------------------ início

func setup(company_id: String, boss_sex := "m", seed := 0, persist_social := false, appearance := {}, career := false) -> void:
	persistent = persist_social
	agency_flow.configure(company_id, career)
	rng.seed = seed if seed != 0 else int(Time.get_unix_time_from_system())
	_event_rng.seed = hash("eventos|" + str(rng.seed) + "|" + company_id)
	for ev: Dictionary in DB.events.values():
		if ev.get("lote", "") == "social_v1":
			_event_social.append(ev)
		else:
			_event_originals.append(ev)
	DB.use_company(company_id)
	company = DB.company
	layout = OfficeLayout.new()
	layout.build(DB.office)
	_cfg_t = DB.cfg("tempo", {})
	for a: Variant in DB.activities.values():
		_acts.append(a)
	var worker_rng := RandomNumberGenerator.new()
	worker_rng.seed = hash("estado|" + company_id + "|" + str(rng.seed))
	for d: Dictionary in NpcStore.cast(company, layout):
		_add(Employee.from_data(d, worker_rng))
	var gen := StaffGen.new()
	gen.rng.seed = rng.randi()
	gen.link_relations(staff)
	social.setup(str(company["id"]), int(rng.seed), persist_social)
	social.load_company(staff)
	money = float(company.get("dinheiro_inicial", 100000))
	var cfg_boss: Dictionary = DB.cfg("chefe." + boss_sex, {}) if appearance.is_empty() else appearance
	var chair := layout.slot_of_owner("mesa_chefe", "chefe")
	boss = {"sexo": boss_sex, "aparencia": cfg_boss.duplicate(), "pos": chair.get("pos", layout.entrance_in),
		"yaw": chair.get("yaw", 0.0), "pose": "sentado_mesa", "moving": false, "path": PackedVector3Array(), "path_i": 0,
		"task": {}, "talking": false, "fala": "", "fala_ate": -1.0, "seat": chair.get("seat", 0.5), "sentado": true,
		"coffee": {}, "coffee_consumed": 0, "coffee_sip_until": -1.0}
	for k in 2:
		projects.append(_new_project(true))
	response.setup(self)
	visit.setup(self)
	improv.setup(self)
	free.setup(self)
	goals.setup(self)
	errands.setup(self)
	brawls.setup(self)
	rumors.setup(self)
	pcs.setup(self)
	confrontation.setup(self)
	breaks.setup(self)
	bonds.setup(self)
	social.peers.setup(self)
	social.feelings.setup(self)
	for i in staff.size():
		social.feelings.introduce(staff[i], staff.slice(0, i))
	social.peers.seed_couples()
	hr.setup(self)
	ai.setup(self)
	_start_day(true)


func _add(e: Employee) -> void:
	staff.append(e)
	by_id[e.id] = e


func active_staff() -> Array[Employee]:
	var out: Array[Employee] = []
	for e in staff:
		if not e.gone():
			out.append(e)
	return out


# ------------------------------------------------------------------ fórmulas

func formula(src: String, vars: Dictionary) -> float:
	if src == "":
		return 0.0
	var names: Array = vars.keys()
	var key := src + "|" + ",".join(PackedStringArray(names))
	var ex: Expression = _expr_cache.get(key)
	if ex == null:
		ex = Expression.new()
		if ex.parse(src, PackedStringArray(names)) != OK:
			push_error("fórmula inválida: %s (%s)" % [src, ex.get_error_text()])
			_expr_cache[key] = ex
			return 0.0
		_expr_cache[key] = ex
	var r: Variant = ex.execute(vars.values(), null, false)
	if ex.has_execute_failed():
		return 0.0
	if r is bool:
		return 1.0 if r else 0.0
	return float(r)


func global_vars() -> Dictionary:
	var n := 0
	var h := 0.0
	var s := 0.0
	var sat := 0.0
	for e in staff:
		if e.gone():
			continue
		n += 1
		h += e.v("humor")
		s += e.v("estresse")
		sat += e.v("satisfacao")
	n = maxi(n, 1)
	var late := 0
	for p: Dictionary in projects:
		if day > int(p["prazo_dia"]):
			late += 1
	return {"hora": hour, "dia": float(day), "dinheiro": money / 1000.0, "estilo": estilo / 100.0, "n": float(n),
		"media_humor": h / n, "media_estresse": s / n, "media_satisfacao": sat / n, "projetos": float(projects.size()),
		"atrasados": float(late), "reputacao": reputacao / 100.0, "almoco": 1.0 if _lunch() else 0.0,
		"expediente": 1.0 if _work_hours() else 0.0}


func _ctx(e: Employee) -> Dictionary:
	var c := global_vars()
	c["chefe_perto"] = 1.0 if boss_near(e) else 0.0
	c["prazo"] = _pressure()
	c["hora_extra"] = 1.0 if e.hora_extra and hour >= float(_cfg_t.get("fim", 18.0)) else 0.0
	c["amigos"] = 1.0 if _best_partner(e) != null else 0.0
	c["crush"] = 0.0
	for o in staff:
		if o != e and o.present() and float(e.rel(o.id)["atracao"]) > 25.0 and o.pos.distance_to(e.pos) < 12.0 and social.feelings.read(e, o).interest >= social.feelings.rules.interest:
			c["crush"] = 1.0
			break
	c["vezes"] = 0.0
	c["testemunhas"] = 0.0
	return e.vars(c)


func _lunch() -> bool:
	var l: Array = _cfg_t.get("almoco", [12.0, 13.5])
	return hour >= float(l[0]) and hour < float(l[1])


func _work_hours() -> bool:
	return hour >= float(_cfg_t.get("inicio", 9.0)) and hour < float(_cfg_t.get("fim", 18.0)) and not _lunch()


func _pressure() -> float:
	var best := 0.0
	for p: Dictionary in projects:
		var left := maxf(0.0, float(p["pontos"]) - float(p["feito"]))
		var days := maxf(0.5, float(p["prazo_dia"]) - day + 1.0 - (hour - 8.0) / 12.0)
		var need := left / days
		best = maxf(best, clampf(need / (_capacity() + 1.0), 0.0, 1.0))
	return best


func _capacity() -> float:
	## Pontos por dia que a equipe faz em média (para medir o aperto dos prazos).
	var per := float(DB.cfg("trabalho.pontos_minuto", 0.02)) * float(company.get("ritmo", 1.0))
	return per * 330.0 * maxf(1.0, float(active_staff().size()))


# ------------------------------------------------------------------ relógio

func tick(dm: float) -> void:
	if not pending_event.is_empty() or day_over:
		return
	abs_min += dm
	hour += dm / 60.0
	_boss_update(dm)
	response.tick()
	if day_over:
		return
	_clear_stale_delegations()
	if _coffee_active():
		var courier: Employee = by_id.get(coffee_order["employee"])
		if courier == null or courier.status != "presente" or abs_min >= float(coffee_order["expires"]):
			_coffee_fail("O funcionário ficou indisponível ou demorou demais.")
	for e in staff:
		_update(e, dm)
	climate.tick(self, dm)
	lounge.tick(self, dm)
	free.tick(dm)
	brawls.tick()
	rumors.tick()
	pcs.tick(dm)
	ai.tick(dm)
	if abs_min >= _next_check and boss.task.get("acao") != "break_time" and visit.guest.is_empty() and not response.serving() and improv.active.is_empty() and confrontation.active.is_empty() and not improv.released:
		_next_check = abs_min + 20.0
		_check_events()
	var fim := float(_cfg_t.get("fim", 18.0))
	var closing := hour >= fim + 0.75 or improv.released or (improv.shortened and hour >= fim - 1)
	if hour >= float(_cfg_t.get("fecha", 20.0)) or (closing and _nobody_in()):
		_end_day()


func _nobody_in() -> bool:
	for e in staff:
		if e.present() or e.status == "fora":
			return false
	return true


func clock_text() -> String:
	var h := int(hour)
	var m := int((hour - h) * 60.0)
	return "%02d:%02d" % [h, m]


func _start_day(first := false) -> void:
	agency_flow.reset_shift()
	day_over = false
	breaks.new_day()
	climate.new_day()
	improv.new_day()
	free.new_day()
	goals.new_day()
	errands.new_day()
	brawls.new_day()
	rumors.new_day()
	pcs.new_day()
	confrontation.new_day()
	_arrived_today.clear()
	_departed_today.clear()
	social.active.clear()
	perception.reset()
	hour = float(_cfg_t.get("abre", 7.5))
	_next_check = abs_min + 30.0
	report = {"dia": day, "receita": 0.0, "salarios": 0.0, "custos": 0.0, "entregues": [], "atrasados": [], "saidas": [], "queixas": 0, "fatos": []}
	response.new_day()
	var ini := float(_cfg_t.get("inicio", 9.0))
	var fim := float(_cfg_t.get("fim", 18.0))
	for e in staff:
		if e.gone():
			e.moving = false
			continue
		if int(e.mente.get("return_day", 0)) > day:
			e.status = "hospital"
			continue
		e.mente.erase("return_day")
		e.mente.erase("suspenso")
		e.status = "casa"
		e.mente.erase("improv_today")
		e.mente.erase("listener")
		e.mente.erase("waiting_for")
		e.moving = false
		e.act = {}
		e.slot = {}
		e.partner = null
		e.talking = false
		e.hora_extra = false
		e.sai_cedo = false
		e.ocupado_chefe = false
		e.produzido_hoje = 0.0
		e.trabalho_min_hoje = 0.0
		e.pos = layout.entrance
		# pontualidade: disciplinado chega antes, quem exagerou na noite chega tarde
		var late := (0.5 - e.t("disciplina")) * 1.1 + rng.randf_range(-0.35, 0.35)
		if e.t("excessos") > 0.6 and rng.randf() < 0.25:
			late += rng.randf_range(0.4, 1.3)
			e.add("energia", -25)
			e.lembrar(day, "Chegou de ressaca.")
		# manias e o caminho de casa também mexem no horário
		var extra_saida := 0.0
		for m: Dictionary in e.manias():
			late += float(m.get("chegada", 0.0)) * rng.randf_range(0.6, 1.2)
			extra_saida += float(m.get("saida", 0.0)) * rng.randf_range(0.5, 1.1)
		var tr_d: Dictionary = e._detail("transportes", str(e.vida.get("transporte", "")))
		if not tr_d.is_empty() and rng.randf() < 0.3:
			late += float(tr_d.get("atraso", 0.0)) * rng.randf_range(0.5, 2.0)
		e.chegada_h = clampf(ini - 0.25 + late, ini - 1.1, ini + 2.0)
		e.saida_h = fim + (e.t("disciplina") - 0.5) * 0.6 + (e.t("ambicao") - 0.5) * 0.8 + rng.randf_range(-0.2, 0.3) + extra_saida
		if first:
			# no primeiro dia o jogo abre com o expediente já rodando
			e.chegada_h = ini - 0.5
	reserved.clear()
	if first:
		hour = ini - 0.4
		for e in staff:
			if not e.gone():
				_arrive_office(e, true)


# ------------------------------------------------------------------ funcionários

func _update(e: Employee, dm: float) -> void:
	if e.status == "hospital" or e.mente.has("casualty"):
		return
	if e.fala_ate > 0.0 and abs_min > e.fala_ate:
		e.fala = ""
		e.fala_ate = -1.0
	if e.gone():
		# A pessoa já saiu da folha, mas ainda precisa chegar ao elevador.
		if e.moving:
			_walk(e, dm)
		return
	if improv.shortened and hour >= e.saida_h and not e.ocupado_chefe and e.status in ["presente", "fora"]:
		improv.send_home(e)
	match e.status:
		"casa":
			if not day_over and not e.sai_cedo and not _departed_today.has(e.id) and hour >= e.chegada_h and hour < e.saida_h - 0.5:
				_arrive_office(e)
			return
		"fora":
			e.act_left -= dm
			_apply_effects(e, e.act.get("efeitos", {}), dm)
			if e.act_left <= 0.0:
				if e.sai_cedo or (hour >= e.saida_h and not e.hora_extra):
					_departed_today[e.id] = true
					e.status = "casa"
					return
				e.status = "presente"
				e.pos = layout.entrance
				_decide(e)
			return
	_needs(e, dm)
	if visit.guest == e.id and e.moving:
		_walk(e, dm)
		return
	if e.ocupado_chefe:
		return
	if e.mente.has("waiting_for"):
		var visitor: Employee = by_id.get(e.mente.waiting_for)
		if visitor == null or visitor.partner != e or not visitor.moving:
			e.mente.erase("waiting_for")
		elif e.act_left <= dm and hour < e.saida_h and e.v("bexiga") < 0.85:
			return
	if e.mente.has("listener"):
		var source: String = e.mente.listener
		if social.active.has(source) and social.active[source].other == e.id:
			return
		e.mente.erase("listener")
	if _coffee_active() and coffee_order["employee"] == e.id and coffee_order["state"] != "solicitado":
		_coffee_update(e, dm)
		return
	if brawls.holds(e) and brawls.update(e, dm):
		return
	if errands.jobs.has(e.id) and errands.update(e, dm):
		return
	if e.doing("agency_phase") and not _agency_valid(e):
		_decide(e)
		return
	if e.moving:
		_walk(e, dm)
		return
	if e.phase == "fazendo":
		e.act_left -= dm
		_apply_effects(e, e.act.get("efeitos", {}), dm)
		var w := float(e.act.get("trabalho", 0.0))
		if w > 0.0:
			_work(e, dm * w)
		if e.partner != null and is_instance_valid(e.partner):
			var p: Employee = e.partner
			if social.active.has(e.id):
				if not p.present() or p.ocupado_chefe or p.moving or e.pos.distance_to(p.pos) > 2.6:
					_finish(e)
					return
				var convo:Dictionary=social.active.get(e.id,{})
				var turn := social.advance(e, p, day, abs_min)
				if not turn.is_empty():
					_say(p if turn["speaker"] == p.id else e, turn["line"])
					if turn["closed"]:
						if convo.get("accepts",false): _commit_handoff(e,p,convo.get("handoff",{}))
						_finish(e)
						return
			_apply_effects(p, e.act.get("efeitos", {}), dm)
			if not e.doing("conversar"):
				e.add_rel(p.id, "amizade", 0.25 * dm)
				p.add_rel(e.id, "amizade", 0.25 * dm)
		if e.act_left <= 0.0:
			_finish(e)
	elif e.status == "presente" and e.act.is_empty():
		_decide(e)


func _needs(e: Employee, dm: float) -> void:
	var n: Dictionary = DB.cfg("necessidades", {})
	e.add("bexiga", float(n.get("bexiga", 0.16)) * dm)
	e.add("fome", float(n.get("fome", 0.11)) * dm * (1.6 if _lunch() else 1.0))
	e.add("social", -float(n.get("social", -0.09)) * dm * (0.5 + e.t("sociabilidade")))
	e.add("energia", float(n.get("energia_parado", -0.02)) * dm)
	e.add("humor", (55.0 - float(e.estado["humor"])) * 0.0025 * dm)
	e.add("medo", (15.0 - float(e.estado["medo"])) * 0.0012 * dm)
	e.add("motivacao", (float(e.estado["satisfacao"]) - float(e.estado["motivacao"])) * 0.0015 * dm)
	if e.v("estresse") > 0.8:
		e.add("humor", -0.04 * dm)
	if _pressure() > 0.7 and e.doing("trabalhar"):
		e.add("estresse", 0.03 * dm * (1.2 - e.t("disciplina") * 0.5))


func _apply_effects(e: Employee, ef: Dictionary, dm: float) -> void:
	for k: String in ef:
		e.add(k, float(ef[k]) * dm)


func _work(e: Employee, dm: float) -> void:
	var base := float(DB.cfg("trabalho.pontos_minuto", 0.02)) * float(company.get("ritmo", 1.0))
	var mood := 0.55 + 0.45 * e.v("motivacao") + 0.15 * e.v("humor") - 0.4 * maxf(0.0, e.v("estresse") - 0.6)
	var energy := 0.45 + 0.55 * e.v("energia")
	var boost := 1.3 if abs_min < e.acelera_ate else 1.0
	var pts := base * (0.45 + e.habilidade) * mood * energy * boost * dm
	pts = ai.on_work(e, pts) * free.focus() * pcs.focus(e)
	e.trabalho_min_hoje += dm
	# Trabalho gasto não é sinônimo de pontos aplicados. Um bloqueio de validação
	# pode limitar a produção; não atribuir ao funcionário crédito que o projeto não recebeu.
	var applied := _progress(pts,true,e.id)
	e.produzido_hoje += applied
	goals.count("pontos", applied)


func _progress(pts: float, from_team := false, worker := "") -> float:
	if projects.is_empty():
		return 0.0
	projects.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["prazo_dia"]) < int(b["prazo_dia"]))
	var p:Dictionary=projects[0]
	if from_team and not agency_flow.state(p).is_empty() and float(p["feito"])>=agency_flow.cap(p)-0.000001:
		for option:Dictionary in projects:
			if float(option["feito"])<agency_flow.cap(option)-0.000001:
				p=option
				break
	if worker!="":
		for candidate:Dictionary in projects:
			if agency_flow.delegation(candidate).get("actor","")==worker and float(candidate["feito"])<agency_flow.cap(candidate)-0.000001:
				p=candidate
				break
	var before := float(p["feito"])
	var assignment:=agency_flow.delegation(p)
	agency_flow.progress(p,pts)
	var applied := float(p["feito"]) - before
	if not assignment.is_empty() and assignment["actor"]==worker:
		assignment["points"]+=maxf(0.0,applied)
		# Se este tick fechou a etapa, o fluxo já copiou a responsabilidade para a assinatura.
		var rows:Array=agency_flow.state(p).get("signoffs",[])
		if not rows.is_empty() and rows.back().get("stage")==assignment["stage"] and rows.back().has("delegation"):
			rows.back()["delegation"]["points"]=assignment["points"]
	if agency_flow.finished(p): _complete_project(p)
	return applied


func _complete_project(p:Dictionary)->void:
	if projects.has(p):
		var late := maxi(0, day - int(p["prazo_dia"]))
		var val := float(p["valor"]) * maxf(0.4, 1.0 - 0.15 * late)
		money += val
		report["receita"] = float(report["receita"]) + val
		report["entregues"].append(p["nome"] + " — " + p["cliente"])
		reputacao = clampf(reputacao + (3.0 if late == 0 else -2.0 * late), 0.0, 100.0)
		_feed("Projeto entregue: %s para %s. Entraram R$ %s." % [p["nome"], p["cliente"], _money(val)], "bom", "")
		ai.world.notice("project_done" if late == 0 else "project_late", null, {"project": p.nome, "project_id": p.get("id", p.nome)})
		var state:=agency_flow.state(p)
		if not state.is_empty():
			report["agency_deliveries"]=report.get("agency_deliveries",[])
			report["agency_deliveries"].append({"id":p["id"],"signoffs":state["signoffs"].duplicate(true),"revenue":val})
		agency_flow.forget(str(p["id"]))
		projects.erase(p)
		if projects.is_empty():
			projects.append(_new_project(true))


func set_boss_offsite(is_away: bool) -> void:
	boss["offsite"] = is_away
	if not is_away and _checks_deferred_offsite:
		_checks_deferred_offsite = false
		_next_check = minf(_next_check, abs_min)

func boss_near(e: Employee) -> bool:
	if not e.present() or bool(boss.get("offsite", false)):
		return false
	var d := (boss["pos"] as Vector3).distance_to(e.pos)
	if d > float(DB.cfg("trabalho.chefe_perto_metros", 7.0)):
		return false
	return _sees(layout.room_at(boss["pos"]), layout.room_at(e.pos))


func _sees(a: String, b: String) -> bool:
	if a == b:
		return true
	var k := a + b if a < b else b + a
	return layout._glass.has(k) or layout._open.has(k)


func workstation_slot(desk: String, tag := "trabalhar") -> Dictionary:
	var slot := layout.slot_of_owner(desk, tag)
	# Os sócios usam o modelo da mesa diretora: o assento visual vem com tag "chefe",
	# mas só mesa_chefe é ocupada pelo jogador.
	if slot.is_empty() and tag == "trabalhar" and desk.begins_with("mesa_socio_"):
		return layout.slot_of_owner(desk, "chefe")
	return slot


func _arrive_office(e: Employee, instant := false) -> void:
	e.status = "presente"
	e.pos = layout.entrance
	e.yaw = PI
	e.act = {}
	if instant:
		var s := workstation_slot(e.mesa, "trabalhar")
		if not s.is_empty():
			e.pos = s["approach"]
	var first_arrival := not _arrived_today.has(e.id)
	_arrived_today[e.id] = true
	if first_arrival:
		ai.on_day_start(e)
	if first_arrival and not instant and rng.randf() < 0.3:
		_say(e, social.bark(e, "chegada", rng.randi()))
	_decide(e)


func _go_home(e: Employee) -> void:
	if e.status == "saindo" or e.gone() or _departed_today.has(e.id):
		return
	errands.drop(e)
	_release(e)
	e.status = "saindo"
	e.act = {"id": "ir_embora", "nome": "indo embora", "onde": "fora"}
	_route(e, layout.entrance)
	if rng.randf() < 0.25:
		_say(e, social.bark(e, "saida", rng.randi()))


func _decide(e: Employee) -> void:
	if brawls.holds(e) or errands.hold(e):
		return
	_release(e)
	if e.status == "saindo" or e.gone():
		return
	var fim := float(_cfg_t.get("fecha", 20.0))
	if (hour >= e.saida_h and not e.hora_extra) or hour >= fim - 0.25 or e.sai_cedo:
		_go_home(e)
		return
	ai.prepare_decision(e)
	social.peers.plan(e)
	var invitation := lounge.option(self, e)
	if _offer_agency_phase(e): return
	var ctx := _ctx(e)
	var scored: Array = []
	for a: Dictionary in _acts:
		if a.has("quando") and formula(str(a["quando"]), ctx) < 0.5:
			continue
		if str(a["id"]) == "fumar" and not e.fuma():
			continue
		if not _available(e, a):
			continue
		var s := formula(str(a.get("peso", "0")), ctx) + rng.randf_range(-0.15, 0.15) + e.mania_bonus(str(a["id"])) + ai.decide_bonus(e, str(a["id"]))
		if a.id == "agua":
			s += climate.drink_bonus(e.id, abs_min)
		if str(a["id"]) == e.last_act:
			s -= 0.45
		if invitation.get("id") == a.id:
			var shared := a.duplicate()
			shared.room = invitation.room
			shared.session = invitation.session
			scored.append([s + float(invitation.bonus), shared])
		else:
			scored.append([s, a])
	if scored.is_empty():
		_start(e, DB.activities.get("trabalhar", {}))
		return
	scored.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var top: Array = scored.slice(0, 3)
	var best: float = top[0][0]
	var total := 0.0
	for x: Array in top:
		total += exp((float(x[0]) - best) * 3.0)
	var r := rng.randf() * total
	var chosen: Dictionary = top[0][1]
	for x: Array in top:
		r -= exp((float(x[0]) - best) * 3.0)
		if r <= 0.0:
			chosen = x[1]
			break
	_start(e, chosen)
	if chosen.has("session"):
		lounge.invited(self, e, chosen)


func _available(e: Employee, a: Dictionary) -> bool:
	match str(a.get("onde", "")):
		"mesa":
			return not workstation_slot(e.mesa, str(a.get("tag", "trabalhar"))).is_empty()
		"vaga":
			return not _free_slot(e, str(a.get("tag", ""))).is_empty()
		"pessoa":
			return _best_partner(e) != null
	return true


func _free_slot(e: Employee, tag: String, room := "") -> Dictionary:
	var best: Dictionary = {}
	var bd := INF
	for s: Dictionary in layout.slots_by_tag(tag):
		if room != "" and s["room"] != room:
			continue
		if reserved.has(s["i"]) and reserved[s["i"]] != e.id:
			continue
		var d := e.pos.distance_squared_to(s["pos"])
		if d < bd:
			bd = d
			best = s
	return best


func _best_partner(e: Employee) -> Employee:
	var best: Employee = null
	var bs := 0.15
	for o in staff:
		# Quem está cumprindo um pedido não é parado no caminho para papear.
		if errands.busy(o) or not social.available(e, o, abs_min):
			continue
		if ai.preferred_peer(e, o):
			return o
		var s := o.t("sociabilidade") * 0.3 - e.pos.distance_to(o.pos) / 60.0 + social.weighted_partner(e, o, abs_min)
		if s > bs:
			bs = s
			best = o
	return best


func _start(e: Employee, a: Dictionary, assigned_slot: Dictionary = {}) -> void:
	if a.is_empty():
		return
	e.act = a
	e.last_act = str(a.get("id", ""))
	ai.on_start(e, e.last_act)
	var dur: Array = a.get("duracao", [10, 20])
	e.act_left = rng.randf_range(float(dur[0]), float(dur[1]))
	e.partner = null
	match str(a.get("onde", "")):
		"mesa":
			e.slot = workstation_slot(e.mesa, str(a.get("tag", "trabalhar")))
			if e.slot.is_empty():
				e.act = {}
				return
			_route_slot(e)
		"vaga":
			e.slot = assigned_slot if not assigned_slot.is_empty() else _free_slot(e, str(a.get("tag", "")), str(a.get("room", "")))
			if e.slot.is_empty():
				e.act = {}
				return
			reserved[e.slot["i"]] = e.id
			_route_slot(e)
		"pessoa":
			var p := _best_partner(e)
			if p == null:
				e.act = {}
				return
			e.partner = p
			p.mente["waiting_for"] = e.id
			p.partner = null
			var dir := (e.pos - p.pos)
			dir.y = 0
			dir = dir.normalized() if dir.length() > 0.01 else Vector3.BACK
			var target := p.pos + dir * TALK_DIST
			if not p.slot.is_empty():
				var fwd := Vector3(sin(float(p.slot["yaw"])), 0, cos(float(p.slot["yaw"])))
				var side := fwd.cross(Vector3.UP).normalized()
				target = p.pos + side * 0.75 + fwd * 0.15
			e.slot = {}
			_route(e, target)
		"fora":
			e.slot = {}
			_route(e, layout.entrance)
		_:
			e.slot = {}
			e.phase = "fazendo"
			e.moving = false


func _route_slot(e: Employee) -> void:
	var pts := layout.path(e.pos, e.slot["approach"])
	pts.append(e.slot["pos"])
	e.path = pts
	e.path_i = 0
	e.moving = true
	e.phase = "indo"
	e.pose = "andar"


func _route(e: Employee, target: Vector3) -> void:
	e.path = layout.path(e.pos, target)
	e.path_i = 0
	e.moving = true
	e.phase = "indo"
	e.pose = "andar"


func _walk(e: Employee, dm: float) -> void:
	var step := WALK * dm * (1.25 if e.status == "saindo" else 1.0)
	while step > 0.0 and e.path_i < e.path.size():
		var tgt: Vector3 = e.path[e.path_i]
		var d := e.pos.distance_to(tgt)
		var dir := tgt - e.pos
		if dir.length() > 0.001:
			e.yaw = atan2(dir.x, dir.z)
		if d <= step:
			e.pos = tgt
			step -= d
			e.path_i += 1
		else:
			e.pos += dir / d * step
			step = 0.0
	if e.path_i >= e.path.size():
		e.moving = false
		_arrived(e)


func _arrived(e: Employee) -> void:
	if visit.guest == e.id and e.status == "presente":
		visit.arrived(e)
		return
	if e.status == "saindo":
		# A rota pela soleira completou. "casa" agora significa fim da jornada, não atraso.
		_departed_today[e.id] = true
		e.status = "casa" if not e.gone() else e.status
		if e.status == "casa":
			e.pos = layout.entrance
		return
	if e.status == "demissionario" or e.status == "demitido":
		return
	if e.act.get("id", "") == Errands.ACT:
		errands.arrived(e)
		return
	match str(e.act.get("onde", "")):
		"fora":
			e.status = "fora"
			e.phase = "fazendo"
			return
		"pessoa":
			var p: Employee = e.partner
			if p != null:
				p.mente.erase("waiting_for")
			if p == null or p.status != "presente" or p.moving or p.ocupado_chefe or p.talking:
				e.partner = null
				_decide(e)
				return
			p.talking = true
			var to := p.pos - e.pos
			e.yaw = atan2(to.x, to.z)
			e.pose = str(e.act.get("pose", "conversar"))
			e.talking = true
			if p.slot.is_empty() or p.doing("conversar"):
				p.yaw = atan2(-to.x, -to.z)
				p.pose = "conversar"
			var current_project := str(projects[0].get("nome", "")) if not projects.is_empty() else ""
			if e.pos.distance_to(p.pos) > 2.6 or layout.room_at(e.pos) != layout.room_at(p.pos):
				_finish(e)
				return
			var opener := social.begin(e, p, day, abs_min, current_project, _pressure())
			if opener == "":
				# O par já conversou há pouco. Não consome humor/amizade repetindo abertura.
				_finish(e)
				return
			p.mente["listener"] = e.id
			var handoff:=_open_handoff(e,p)
			if not handoff.is_empty():
				social.active[e.id]["handoff"]=handoff
				if social.active[e.id]["accepts"]:
					var subject:=str(project_by_id(handoff["project"])["nome"])
					opener=("%s, posso te atualizar sobre %s?" if handoff["owner"]==e.id else "%s, você pode me atualizar sobre %s?") % [p.apelido,subject]
			_say(e, opener)
		_:
			if not e.slot.is_empty():
				e.pos = e.slot["pos"]
				e.yaw = e.slot["yaw"]
				e.pose = str(e.act.get("pose", e.slot.get("pose", "em_pe_usando")))
			else:
				e.pose = "em_pe"
			if e.act.has("fala") and rng.randf() < 0.3:
				_say(e, social.bark(e, str(e.act["fala"]), rng.randi()))
	e.phase = "fazendo"
	if e.doing("visitar_rh") and _rh_at_station(e):
		_feed("%s chegou ao RH e iniciou o atendimento." % e.apelido, "info", e.id)


func _finish(e: Employee) -> void:
	if e.doing("agency_phase") and _agency_valid(e) and e.phase=="fazendo" and not e.moving and e.pos.distance_to(e.slot["pos"])<=0.20:
		var p:=project_by_id(str(e.act["agency_project"]))
		agency_flow.sign(p,e,day,abs_min)
		if agency_flow.finished(p): _complete_project(p)
	if e.doing("visitar_rh"):
		if _rh_at_station(e):
			_feed("%s concluiu o atendimento no RH." % e.apelido, "info", e.id)
		else:
			_feed("Atendimento de %s interrompido: o posto de RH ficou indisponível." % e.apelido, "info", e.id)
	if e.partner != null:
		var p: Employee = e.partner
		if not p.ocupado_chefe:
			p.talking = false
		p.mente.erase("listener")
		p.mente.erase("waiting_for")
		if p.slot.is_empty() and not p.moving and not p.ocupado_chefe:
			p.pose = "em_pe"
		e.partner = null
	e.talking = false
	_decide(e)


func _offer_agency_phase(e:Employee)->bool:
	if not agency_flow.enabled or day_over or not pending_event.is_empty() or not _work_hours() or e.saida_h-hour<0.30:
		return false
	for p:Dictionary in projects:
		if not agency_flow.offer(p,e,staff,abs_min):continue
		var spec:=agency_flow.phase(p)
		# Usar só o posto do responsável ou uma vaga com o uso/ambiente da etapa.
		var own_desk:=bool(spec.get("desk",spec["room"]==""))
		var candidates:Array=[workstation_slot(e.mesa,"trabalhar")] if own_desk else layout.slots_by_tag(str(spec.get("tag","reuniao")))
		var chosen:Dictionary={}
		var route:=PackedVector3Array()
		var distance:=INF
		for spot:Dictionary in candidates:
			if spot.is_empty() or reserved.has(spot["i"]) or (spec["room"]!="" and spot["room"]!=spec["room"]) \
				or (spec.has("owner") and spot["owner"]!=spec["owner"]):
				continue
			var d:=e.pos.distance_squared_to(spot["approach"])
			if d>=distance:continue
			var walk:=_agency_path(e.pos,spot)
			if walk.is_empty():continue
			chosen=spot
			route=walk
			distance=d
		if chosen.is_empty():
			agency_flow.block(p,e,abs_min)
			continue
		e.slot=chosen
		reserved[chosen["i"]]=e.id
		agency_flow.reserve(p,e,chosen,abs_min)
		e.act={"id":"agency_phase","nome":spec["label"],"onde":"vaga","agency_project":p["id"],"efeitos":{"energia":-0.045}}
		e.act_left=float(spec["minutes"])*lerpf(1.18,0.87,clampf(e.habilidade,0.0,1.0))
		e.last_act="agency_phase"
		e.partner=null
		e.path=route
		e.path_i=0
		e.moving=true
		e.phase="indo"
		e.pose="andar"
		return true
	return false


func _agency_path(origin:Vector3,slot:Dictionary)->PackedVector3Array:
	var a:=layout.free_cell_near(layout.to_cell(origin))
	var to:Vector3=slot["approach"]
	var b:=layout.to_cell(to)
	var trace:=PackedVector3Array()
	if layout.nav.is_point_solid(b) or layout.room_at(to)!=slot["room"]:return trace
	var ids:=layout.nav.get_id_path(a,b)
	if ids.is_empty() or not layout._clear(layout.cell_pos(b),to):return trace
	for cell:Vector2i in ids: trace.append(layout.cell_pos(cell))
	trace.append(to)
	trace.append(slot["pos"])
	return trace


func _agency_valid(e:Employee)->bool:
	var p:=project_by_id(str(e.act.get("agency_project","")))
	if not agency_flow.valid(p,e,reserved,abs_min):return false
	if e.moving and e.path_i<e.path.size()-1:
		var next:=e.path[e.path_i]
		if layout.nav.is_point_solid(layout.to_cell(next)) or (not layout.nav.is_point_solid(layout.to_cell(e.pos)) and not layout._clear(e.pos,next)):
			return false
	return true


func _release(e: Employee) -> void:
	if e.doing("agency_phase"):agency_flow.release(e,abs_min)
	social.interrupted(e.id)
	if not e.slot.is_empty() and reserved.get(e.slot["i"], "") == e.id:
		reserved.erase(e.slot["i"])
	if e.partner != null:
		if not e.partner.ocupado_chefe:
			e.partner.talking = false
		e.partner.mente.erase("listener")
		e.partner.mente.erase("waiting_for")
		e.partner = null
	e.talking = false
	e.act = {}
	e.phase = ""


static func gtext(text: String, fem: bool) -> String:
	## "obrigado(a)", "dele(a)", "senhor(a)" viram a forma certa.
	if text.find("(a)") < 0:
		return text
	var out := ""
	var parts := text.split("(a)")
	for i in parts.size():
		var p := parts[i]
		if i < parts.size() - 1 and fem:
			var last := p.right(1)
			if last == "o" or last == "e":
				p = p.left(p.length() - 1) + "a"
			else:
				p += "a"
		out += p
	return out


func boss_fem() -> bool:
	return str(boss.get("sexo", "m")) == "f"


func _say(e: Employee, text: String) -> void:
	if text == "":
		return
	text = text.replace("senhor(a)", "senhora" if boss_fem() else "senhor")
	e.fala = gtext(text.replace("{chefe}", "chefe"), e.sexo == "f")
	e.fala_ate = abs_min + 5.0


func _feed(text: String, kind := "info", who := "") -> void:
	log.push_front({"dia": day, "hora": clock_text(), "texto": text, "tipo": kind, "quem": who})
	if log.size() > 200:
		log.pop_back()
	feed.emit(text, kind, who)


# ------------------------------------------------------------------ chefe

func encounter(id: String) -> Dictionary:
	## Só existe durante a fala presencial. A camada visual pode ler sem reservar
	## pessoas, resolver efeitos ou fazer buscas de caminho a cada quadro.
	var task: Dictionary = boss.get("task", {})
	var target := str(task.get("alvo", ""))
	var chief := id == "boss"
	var e: Employee = by_id.get(target if chief else id)
	if e == null or e.moving or not e.talking or e.status != "presente":
		return {}
	var start := 0.0
	var duration := 0.0
	var lead := chief
	var kind := ""
	var mood := "neutral"
	var player_choice := false
	var other := ""
	var to := Vector3.ZERO
	var speaking := false
	if (chief or id == target) and boss.talking and not boss.moving and e.ocupado_chefe:
		other = e.id if chief else "boss"
		to = e.pos - (boss.pos as Vector3)
		if not chief:
			to = -to
		start = task.get("started", abs_min)
		duration = maxf(0.1, float(task.get("ate", abs_min)) - start)
		kind = task.get("acao", "conversar")
		mood = task.get("mood", "neutral")
		player_choice = task.get("player_choice", false)
		speaking = lead == (abs_min - start < duration * 0.4)
	elif not chief:
		var source: String = e.mente.get("listener", id)
		var turn: Dictionary = social.active.get(source, {})
		if turn.is_empty():
			return {}
		lead = source == id
		other = turn.other if lead else source
		var partner: Employee = by_id.get(other)
		if partner == null or partner.moving or not partner.talking or not partner.present():
			return {}
		to = partner.pos - e.pos
		kind = turn.kind
		mood = turn.get("mood", "friendly" if turn.accepts else "boundary")
		start = turn.started
		duration = 4.3
		speaking = lead == (turn.turn == 0)
	else:
		return {}
	if to.length() > 2.6:
		return {}
	return {"other": other, "position": (boss.pos if chief else e.pos) + to, "yaw": atan2(to.x, to.z),
		"kind": kind, "mood": mood, "speaking": speaking, "since": start, "elapsed": abs_min - start,
		"duration": duration, "role": "lead" if lead else "reply", "player_choice": player_choice}


func boss_walk_to(p: Vector3, running := false) -> void:
	if not visit.guest.is_empty() or response.serving() or not improv.active.is_empty() or boss.task.get("acao") in ["confrontation", "break_time"]:
		return
	if boss.talking:
		_boss_release()
	if _intercept_service_departure():
		return
	_boss_release_service()
	_coffee_cancel_unheard()
	_rh_before_move()
	boss["task"] = {}
	_boss_route(p)
	if running:
		boss.pose = "correr"


func boss_go_desk() -> void:
	if not visit.guest.is_empty() or response.serving() or not improv.active.is_empty() or boss.task.get("acao") in ["confrontation", "break_time"]:
		return
	if boss.talking:
		_boss_release()
	if bool(boss.get("offsite", false)) or _intercept_service_departure():
		return
	_boss_release_service()
	_coffee_cancel_unheard()
	_rh_before_move()
	var chair := layout.slot_of_owner("mesa_chefe", "chefe")
	if chair.is_empty():
		return
	boss["task"] = {"sentar": true}
	var pts := layout.path(boss["pos"], chair["approach"])
	pts.append(chair["pos"])
	boss["path"] = pts
	boss["path_i"] = 0
	boss["moving"] = true
	boss["sentado"] = false
	boss["pose"] = "andar"


func _boss_route(p: Vector3) -> void:
	boss["path"] = layout.path(boss["pos"], p)
	boss["path_i"] = 0
	boss["moving"] = true
	boss["sentado"] = false
	boss["pose"] = "andar"


func can_act(e: Employee, action_id: String) -> String:
	## "" se pode; senão o motivo.
	if bonds.handles(action_id):
		return bonds.reason(e, action_id)
	var a: Dictionary = DB.boss_actions.get(action_id, {})
	if a.is_empty():
		return "ação desconhecida"
	if (boss["task"] as Dictionary).has("service"):
		return "Conclua ou saia do atendimento atual primeiro."
	if action_id == "mandar_rh" and layout.slots_by_tag("rh").is_empty():
		return "Não há atendimento de RH neste escritório."
	if action_id == "mandar_cafe":
		if _coffee_active():
			return "Já tem um café a caminho."
		if not (boss.get("coffee", {}) as Dictionary).is_empty():
			return "Beba o café que você já recebeu primeiro."
		if layout.slots_by_tag("cafe").is_empty():
			return "Não há cafeteira neste escritório."
	elif _coffee_active() and coffee_order["employee"] == e.id and not a.get("demite", false):
		return "Essa pessoa está ocupada com a entrega do café."
	if not e.present() or e.status == "saindo":
		return "%s não está no escritório" % e.apelido
	if e.doing("visitar_rh"):
		return "%s está a caminho ou em atendimento no RH." % e.apelido
	var cd := float(a.get("cooldown", 0))
	if abs_min - e.ultima(action_id) < cd:
		return "cedo demais para repetir"
	if a.has("requer"):
		var c := _ctx(e)
		if formula(str(a["requer"]), c) < 0.5:
			return "não se aplica a %s agora" % e.apelido
	if float(a.get("dinheiro", 0)) < 0 and money + float(a["dinheiro"]) < 0:
		return "sem caixa"
	if not boss["task"].is_empty() and boss["task"].has("acao"):
		return "você já está indo falar com alguém"
	return ""


func request_chat(e: Employee) -> bool:
	if e.status != "presente" or not boss.task.is_empty() or e.talking or e.ocupado_chefe:
		return false
	var room := layout.room_at(e.pos)
	if room == "" or OfficePerception._private_room(layout, room) or boss.get("offsite", false):
		return false
	boss.task = {"acao": "open_chat", "alvo": e.id, "limit": abs_min + 40.0}
	_boss_route(_spot_near(e))
	return true


func boss_act(target_id: String, action_id: String) -> String:
	if bool(boss.get("offsite", false)):
		return "volte ao escritório para conversar com a equipe"
	var e: Employee = by_id.get(target_id)
	if e == null:
		return "ninguém"
	var why := can_act(e, action_id)
	if why != "":
		return why
	if action_id == "mandar_cafe":
		_coffee_serial += 1
		coffee_order = {"id": _coffee_serial, "employee": e.id, "state": "solicitado", "day": day,
			"expires": abs_min + 65.0, "cup": {}, "retry_at": abs_min}
	boss["task"] = {"acao": action_id, "alvo": target_id}
	if bonds.handles(action_id):
		boss.task.limit = abs_min + 40.0
	if (boss["pos"] as Vector3).distance_to(e.pos) <= 1.6 and (not bonds.handles(action_id) or layout.room_at(e.pos) == layout.room_at(boss.pos)):
		_boss_perform()
	else:
		_boss_route(_spot_near(e))
	return ""


func _spot_near(e: Employee) -> Vector3:
	var fwd := Vector3(sin(e.yaw), 0, cos(e.yaw))
	var cand := [e.pos + fwd * 0.95, e.pos + fwd.cross(Vector3.UP) * 0.9, e.pos - fwd.cross(Vector3.UP) * 0.9, e.pos - fwd * 0.95]
	if not e.slot.is_empty():
		var sf := Vector3(sin(float(e.slot["yaw"])), 0, cos(float(e.slot["yaw"])))
		var side := sf.cross(Vector3.UP).normalized()
		cand = [e.pos + side * 0.8 - sf * 0.1, e.pos - side * 0.8 - sf * 0.1, e.pos - sf * 0.9]
	for c: Vector3 in cand:
		var cell := layout.to_cell(c)
		if layout.nav.is_in_boundsv(cell) and not layout.nav.is_point_solid(cell):
			return c
	return cand[0]


func _boss_update(dm: float) -> void:
	if boss["fala_ate"] > 0.0 and abs_min > float(boss["fala_ate"]):
		boss["fala"] = ""
		boss["fala_ate"] = -1.0
	var task: Dictionary = boss["task"]
	if task.get("acao") == "break_time":
		breaks.tick(task)
		return
	if not visit.guest.is_empty() and visit.tick():
		return
	if not improv.active.is_empty():
		improv.tick()
		return
	if not confrontation.active.is_empty():
		confrontation.tick()
		return
	if task.get("acao") == "confrontation" and confrontation.approach(task):
		return
	if task.has("service_until"):
		if abs_min >= float(task["service_until"]):
			task.erase("service_until")
			if task.get("manual", false):
				task["service_stage"] = "ready_exit"
				_feed("Você terminou. Abra e saia para liberar o local.")
			else:
				_feed("Concluído · " + str(task.get("label", layout.room_name(str(task["service"])))))
				_boss_release_service()
		return
	if task.has("ate"):
		if task.has("reply_at") and abs_min >= float(task.reply_at):
			task.erase("reply_at")
			boss.fala = ""
			var actor: Employee = by_id.get(task.alvo)
			if actor != null and actor.present() and actor.ocupado_chefe:
				_say(actor, task.reply)
		if abs_min >= float(task["ate"]):
			_boss_release()
		return
	if task.has("limit") and abs_min > float(task.limit):
		boss.task = {}
		boss.moving = false
		boss.pose = "em_pe"
		_feed("O caminho ficou bloqueado. Tente a conversa outra hora.")
		return
	if boss["moving"]:
		var step := WALK * 1.15 * dm * breaks.pace()
		if boss.pose == "correr" and task.is_empty():
			step *= RUN_MULTIPLIER
		elif boss.pose == "esgueirar":
			step *= SNEAK_MULTIPLIER
		if abs_min < float(boss.get("wound_until", -1.0)):
			step *= float(confrontation.data.wound_speed)
		var path: PackedVector3Array = boss["path"]
		var i: int = boss["path_i"]
		var pos: Vector3 = boss["pos"]
		# perseguir alvo que se mexeu
		if task.has("alvo"):
			var e: Employee = by_id.get(task["alvo"])
			if e == null or not e.present() or (task.get("acao") == "mandar_rh" and e.status != "presente"):
				_rh_cancel_unheard(task, "a pessoa não está mais disponível.")
				boss["task"] = {}
			elif pos.distance_to(e.pos) <= 1.4 and (not task.has("limit") or layout.room_at(pos) == layout.room_at(e.pos)):
				boss["moving"] = false
				_boss_perform()
				return
			elif path.size() > 0 and path[-1].distance_to(e.pos) > 1.8:
				_boss_route(_spot_near(e))
				return
		while step > 0.0 and i < path.size():
			var d := pos.distance_to(path[i])
			var dir := path[i] - pos
			if dir.length() > 0.001:
				boss["yaw"] = atan2(dir.x, dir.z)
			if d <= step:
				pos = path[i]
				step -= d
				i += 1
			else:
				pos += dir / d * step
				step = 0.0
		boss["pos"] = pos
		boss["path_i"] = i
		if i >= path.size():
			boss["moving"] = false
			boss["pose"] = "em_pe"
			if task.has("sentar"):
				var chair := layout.slot_of_owner("mesa_chefe", "chefe")
				boss["pos"] = chair["pos"]
				boss["yaw"] = chair["yaw"]
				boss["pose"] = "sentado_mesa"
				boss["seat"] = chair["seat"]
				boss["sentado"] = true
				if visit.guest.is_empty():
					boss["task"] = {}
			elif task.has("acao"):
				_boss_perform()
			elif task.has("service"):
				var slot: Dictionary = task["slot"]
				match str(task.get("service_stage", "")):
					"approaching":
						task["service_stage"] = "at_door"
						_feed("Você chegou ao local reservado. Escolha usar ou sair.")
					"leaving":
						_boss_release_service()
					_:
						boss["yaw"] = slot["yaw"]
						boss["pose"] = slot["pose"]
						boss["seat"] = slot["seat"]
						boss["sentado"] = slot["tag"] == "banheiro" or slot.pose in ["sentado", "sentado_mesa", "sentado_reuniao", "comer", "relaxar"]
						task["service_stage"] = "using"
						task["service_until"] = abs_min + (2.0 if slot["tag"] == "pia" else (3.0 if slot["tag"] == "banheiro" else 4.0))
						if slot.tag == "air_conditioner":
							task.label = climate.toggle(self, slot.room)
							task.service_until = abs_min + 1.0
							_feed(task.label)
						elif task.has("object_index"):
							lounge.start(self, task)
						else:
							_feed("Você chegou: " + layout.room_name(str(task["service"])) + ".")


func _boss_release() -> void:
	var task: Dictionary = boss["task"]
	boss["task"] = {}
	boss["talking"] = false
	boss["pose"] = "em_pe"
	var e: Employee = by_id.get(task.get("alvo", ""))
	if e != null:
		e.ocupado_chefe = false
		e.talking = false
		var next: String = task.get("depois", "")
		if next == "visitar_rh":
			_start_rh_visit(e)
			return
		if e.gone() or e.status == "saindo":
			return
		if next == "entregar_cafe":
			if _coffee_active() and coffee_order["employee"] == e.id:
				_coffee_go_prepare(e)
			return
		var forced := {"chora": "chorar", "trabalhar": "trabalhar"}
		if forced.has(next):
			var fa: Dictionary = DB.activities.get(forced[next], {})
			_release(e)
			if not fa.is_empty() and _available(e, fa):
				_start(e, fa)
			else:
				_decide(e)
			return
		match next:
			"embora":
				_go_home(e)
			_:
				if e.slot.is_empty() or e.phase != "fazendo":
					_decide(e)


# ------------------------------------------------------------------ encaminhamento ao RH

func _rh_before_move() -> void:
	var task: Dictionary = boss["task"]
	if task.get("depois", "") == "visitar_rh":
		# A pessoa já ouviu a ordem. Sair não desfaz a conversa nem bloqueia o NPC.
		_boss_release()
	else:
		_rh_cancel_unheard(task, "você saiu antes de falar com a pessoa.")


func _rh_cancel_unheard(task: Dictionary, reason: String) -> void:
	if task.get("acao", "") == "mandar_rh" and not task.has("ate"):
		_feed("Encaminhamento ao RH não foi comunicado: " + reason, "info", str(task.get("alvo", "")))


func _rh_at_station(e: Employee) -> bool:
	return not e.moving and e.slot.get("tag", "") == "rh" and reserved.get(e.slot["i"], "") == e.id \
		and layout.room_at(e.pos) == e.slot["room"] and e.pos.distance_to(e.slot["pos"]) <= 0.12


func _start_rh_visit(e: Employee) -> void:
	if e.status != "presente":
		_feed("Encaminhamento de %s não iniciado: a pessoa não está disponível no escritório." % e.apelido, "info", e.id)
		return
	var visit: Dictionary = DB.activities.get("visitar_rh", {})
	var spot: Dictionary = {}
	var available := 0
	var distance := INF
	var stations := layout.slots_by_tag("rh")
	for candidate: Dictionary in stations:
		if reserved.has(candidate["i"]) and reserved[candidate["i"]] != e.id:
			continue
		available += 1
		var d := e.pos.distance_squared_to(candidate["approach"])
		if d < distance and _service_reachable(e.pos, candidate["approach"]):
			distance = d
			spot = candidate
	_release(e)
	if visit.is_empty() or spot.is_empty():
		var reason := "o RH está sem caminho livre"
		if visit.is_empty() or stations.is_empty():
			reason = "não há atendimento de RH neste escritório"
		elif available == 0:
			reason = "o RH está ocupado"
		_feed("%s não foi ao RH: %s. Pode tentar de novo depois." % [e.apelido, reason], "info", e.id)
		_decide(e)
		return
	# Reserva exatamente a vaga que passou na verificação de caminho.
	_start(e, visit, spot)
	_feed("%s está indo ao RH." % e.apelido, "info", e.id)


# ------------------------------------------------------------------ destinos internos

func internal_destinations() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for room: String in layout.rooms:
		var desc: Dictionary = layout.rooms[room]
		var tag := str(desc.get("navegacao", ""))
		if tag == "":
			continue
		for slot: Dictionary in layout.slots_by_tag(tag):
			if slot["room"] == room:
				out.append({"room": room, "name": layout.room_name(room), "tag": tag})
				break
	return out


func _service_reachable(from: Vector3, target: Vector3) -> bool:
	var a := layout.free_cell_near(layout.to_cell(from))
	var b := layout.free_cell_near(layout.to_cell(target))
	return not layout.nav.get_id_path(a, b).is_empty()


func boss_go_service(room: String, fixture := "", selection := -1) -> String:
	if response.serving():
		return "Aguarde o fim da ocorrência."
	if bool(boss.get("offsite", false)):
		return "Volte ao escritório para usar esse local."
	if day_over or not pending_event.is_empty():
		return "Conclua o evento antes de sair."
	if not (boss["task"] as Dictionary).is_empty():
		return "Conclua ou cancele a ação atual primeiro."
	var tag := str((layout.rooms.get(room, {}) as Dictionary).get("navegacao", ""))
	if tag == "":
		return "Esse destino não existe neste escritório."
	var manual := fixture != ""
	if manual:
		if tag != "banheiro" or not fixture in ["banheiro", "pia"]:
			return "Essa instalação não pertence a este local."
		tag = fixture
	var pos: Vector3 = boss["pos"]
	var dest: Dictionary = {}
	var distance := INF
	for spot: Dictionary in layout.slots_by_tag(tag):
		if spot["room"] != room or reserved.has(spot["i"]) or (selection >= 0 and spot["i"] != selection):
			continue
		var d := pos.distance_squared_to(spot["approach"])
		if d < distance and _service_reachable(pos, spot["approach"]):
			distance = d
			dest = spot
	if dest.is_empty():
		return layout.room_name(room) + " está ocupado ou sem caminho livre."
	reserved[dest["i"]] = "_chefe_servico"
	boss["task"] = {"service": room, "slot": dest, "manual": manual,
		"service_stage": "approaching" if manual else "entering"}
	_boss_route(dest["approach"])
	if not manual:
		var route: PackedVector3Array = boss["path"]
		route.append(dest["pos"])
		boss["path"] = route
	return ""


func boss_use_fixture() -> bool:
	var task: Dictionary = boss.get("task", {})
	if not task.has("service") or task.get("service_stage") != "at_door" or day_over or not pending_event.is_empty():
		return false
	var slot: Dictionary = task["slot"]
	if reserved.get(slot["i"], "") != "_chefe_servico":
		return false
	task["service_stage"] = "entering"
	_boss_route(slot["approach"])
	var route: PackedVector3Array = boss["path"]
	route.append(slot["pos"])
	boss["path"] = route
	return true


func boss_leave_fixture() -> bool:
	var task: Dictionary = boss.get("task", {})
	if not task.has("service") or day_over or not pending_event.is_empty():
		return false
	if task.get("service_stage") == "leaving":
		return false
	if task.get("service_stage") in ["approaching", "at_door"]:
		_boss_release_service()
		return true
	task.erase("service_until")
	task["service_stage"] = "leaving"
	_boss_route(task["slot"]["approach"])
	return true


func _intercept_service_departure() -> bool:
	var task: Dictionary = boss.get("task", {})
	if not task.get("manual", false):
		return false
	if task.get("service_stage") in ["approaching", "at_door"]:
		return false # a rota inicial pode ser cancelada no clique
	boss_leave_fixture()
	return true


func fixture_door_closed(slot_i: int) -> bool:
	var occupant := str(reserved.get(slot_i, ""))
	if occupant == "":
		return false
	if occupant == "_chefe_servico":
		var task: Dictionary = boss.get("task", {})
		var slot: Dictionary = task.get("slot", {})
		return slot.get("tag") == "banheiro" and task.get("service_stage") in ["using","ready_exit"]
	var e: Employee = by_id.get(occupant)
	return e != null and e.status == "presente" and e.slot.get("i", -1) == slot_i and e.slot.get("tag", "") == "banheiro" and e.phase == "fazendo" and not e.moving



func _boss_release_service() -> void:
	var task: Dictionary = boss.get("task", {})
	if not task.has("service"):
		return
	if task.has("object_index") and task.get("service_stage") == "using" and task.slot.tag != "air_conditioner":
		lounge.end_use(self, task)
	var i: int = task["slot"]["i"]
	if reserved.get(i) == "_chefe_servico":
		reserved.erase(i)
	boss["task"] = {}
	boss["moving"] = false
	boss["pose"] = "em_pe"
	boss["sentado"] = false


# ------------------------------------------------------------------ favor: café para o chefe

func _coffee_active() -> bool:
	return coffee_order.get("state", "") in COFFEE_ACTIVE


func _coffee_cancel_unheard() -> void:
	# Mover antes de falar cancela a solicitação. Depois de aceita, o entregador acompanha o chefe.
	if coffee_order.get("state") == "solicitado":
		_coffee_fail("Você interrompeu o pedido antes de falar.", "cancelado")
	elif coffee_order.get("state") == "aceito" and (boss["task"] as Dictionary).get("acao", "") == "mandar_cafe":
		_boss_release()


func boss_cancel_coffee() -> bool:
	if not _coffee_active():
		return false
	_coffee_fail("Você cancelou o pedido.", "cancelado")
	return true


func boss_drink_coffee() -> bool:
	var cup: Dictionary = boss.get("coffee", {})
	if cup.is_empty() or day_over or not pending_event.is_empty():
		return false
	boss["coffee"] = {}
	boss["coffee_consumed"] = int(boss.get("coffee_consumed", 0)) + 1
	boss["coffee_sip_until"] = abs_min + 1.0
	if coffee_order.get("id") == cup.get("id"):
		coffee_order["state"] = "consumido"
	_feed("Você tomou o café.", "info", str(cup.get("employee", "")))
	return true


func _coffee_fail(reason: String, result := "falhou") -> void:
	if not _coffee_active():
		return
	var previous := str(coffee_order["state"])
	coffee_order["state"] = result
	coffee_order["reason"] = reason
	coffee_order["cup"] = {}
	var e: Employee = by_id.get(coffee_order["employee"])
	var task: Dictionary = boss["task"]
	if task.get("acao", "") == "mandar_cafe" and task.get("alvo", "") == coffee_order["employee"]:
		boss["task"] = {}
		boss["talking"] = false
		if not boss["moving"]:
			boss["pose"] = "em_pe"
		if e != null:
			e.talking = false
			e.ocupado_chefe = false
	if e != null and e.present() and not e.ocupado_chefe and (e.doing(COFFEE_WALK_TO) or e.doing(COFFEE_CARRY) or previous == "aceito"):
		e.moving = false
		_decide(e)
	_feed("Café não entregue: " + reason, "info", str(coffee_order["employee"]))


func _coffee_go_prepare(e: Employee) -> void:
	_release(e)
	e.slot = {}
	e.moving = false
	e.pose = "em_pe"
	e.act = {"id": COFFEE_WALK_TO, "nome": "preparar café para o chefe"}
	if layout.slots_by_tag("cafe").is_empty():
		_coffee_fail("Não há cafeteira disponível no escritório.")
		return
	var spot := _free_slot(e, "cafe")
	if spot.is_empty():
		coffee_order["state"] = "aguardando"
		coffee_order["retry_at"] = abs_min + 2.0
		return
	var a := layout.free_cell_near(layout.to_cell(e.pos))
	var b := layout.free_cell_near(layout.to_cell(spot["approach"]))
	if layout.nav.get_id_path(a, b).is_empty():
		_coffee_fail("O caminho até a cafeteira está bloqueado.")
		return
	e.slot = spot
	reserved[spot["i"]] = e.id
	coffee_order["state"] = "preparando"
	coffee_order["ready_at"] = -1.0
	coffee_order["expires"] = abs_min + 75.0
	_route_slot(e)


func _coffee_update(e: Employee, dm: float) -> void:
	match coffee_order["state"]:
		"aguardando":
			if abs_min >= float(coffee_order["retry_at"]):
				_coffee_go_prepare(e)
		"preparando":
			if e.moving:
				_walk(e, dm)
				return
			if float(coffee_order["ready_at"]) < 0.0:
				coffee_order["ready_at"] = abs_min + 2.0
				return
			if abs_min >= float(coffee_order["ready_at"]):
				_release(e)
				e.slot = {}
				e.act = {"id": COFFEE_CARRY, "nome": "levar café ao chefe"}
				coffee_order["cup"] = {"id": coffee_order["id"], "employee": e.id, "prepared_at": abs_min}
				coffee_order["state"] = "retornando"
				coffee_order["expires"] = abs_min + 65.0
				coffee_order["retry_at"] = abs_min
		"retornando":
			var boss_pos: Vector3 = boss["pos"]
			if not boss["moving"] and not boss["talking"] and e.pos.distance_to(boss_pos) <= COFFEE_REACH and layout.room_at(e.pos) == layout.room_at(boss_pos):
				_coffee_deliver(e)
				return
			if abs_min >= float(coffee_order["retry_at"]) and (not e.moving or (coffee_order.get("target", Vector3.INF) as Vector3).distance_to(boss_pos) > 2.1):
				coffee_order["retry_at"] = abs_min + 1.0
				coffee_order["target"] = boss_pos
				var p := _coffee_delivery_spot(e.pos, boss_pos)
				if p.is_finite():
					_route(e, p)
			if e.moving:
				_walk(e, dm)


func _coffee_delivery_spot(from: Vector3, target: Vector3) -> Vector3:
	var room := layout.room_at(target)
	if room == "":
		return Vector3.INF
	var start := layout.free_cell_near(layout.to_cell(from))
	for offset: Vector3 in [Vector3(0.75,0,0), Vector3(-0.75,0,0), Vector3(0,0,0.75), Vector3(0,0,-0.75), Vector3.ZERO]:
		var cell := layout.free_cell_near(layout.to_cell(target + offset))
		var p := layout.cell_pos(cell)
		if layout.room_at(p) == room and p.distance_to(target) <= COFFEE_REACH and not layout.nav.get_id_path(start, cell).is_empty():
			return p
	return Vector3.INF


func _coffee_deliver(e: Employee) -> void:
	var cup: Dictionary = coffee_order["cup"]
	if cup.is_empty() or not (boss.get("coffee", {}) as Dictionary).is_empty():
		_coffee_fail("Não foi possível transferir a xícara.")
		return
	boss["coffee"] = cup
	coffee_order["cup"] = {}
	coffee_order["state"] = "entregue"
	coffee_order["delivered_at"] = abs_min
	e.lembrar(day, "Entregou o café que o chefe pediu.")
	_feed("%s entregou seu café. Você pode bebê-lo." % e.apelido, "bom", e.id)
	e.moving = false
	_decide(e)


func _boss_perform() -> void:
	var task: Dictionary = boss["task"]
	if task.get("acao") == "improv":
		improv.begin(task)
		return
	if task.get("acao") == "confrontation":
		confrontation.begin(task)
		return
	if task.get("acao") == "free":
		free.arrive(task)
		return
	var a: Dictionary = DB.boss_actions.get(task.get("acao", ""), {})
	var e: Employee = by_id.get(task.get("alvo", ""))
	var aid := str(task.get("acao", ""))
	var personal := bonds.handles(aid)
	if e == null or e.status != "presente" or (a.is_empty() and not personal and aid != "open_chat"):
		_rh_cancel_unheard(task, "a pessoa não está mais disponível.")
		boss["task"] = {}
		return
	if personal or aid == "open_chat":
		var room := layout.room_at(e.pos)
		if e.talking or e.ocupado_chefe or e.doing("visitar_rh") or e.doing("banheiro") or OfficePerception._private_room(layout, room):
			boss.task = {}
			_feed("A pessoa está ocupada ou em local reservado. Aguarde para conversar.", "info", e.id)
			return
		if (boss.pos as Vector3).distance_to(e.pos) > 1.8 or room != layout.room_at(boss.pos):
			_boss_route(_spot_near(e))
			return
		boss.moving = false
		if aid == "open_chat":
			boss.task = {}
			chat_reached.emit(e.id)
			return
	var was_working := e.doing("trabalhar") and e.phase == "fazendo"
	var was_slacking := e.doing("enrolar") or e.doing("sinuca") or e.doing("descansar") or e.doing("conversar")
	# os dois param e se olham
	boss.moving = false
	e.moving = false
	e.ocupado_chefe = true
	social.interrupted(e.id)
	if e.partner != null:
		if not e.partner.ocupado_chefe:
			e.partner.talking = false
		e.partner.mente.erase("listener")
		e.partner.mente.erase("waiting_for")
		e.partner = null
	var to: Vector3 = e.pos - (boss["pos"] as Vector3)
	boss["yaw"] = atan2(to.x, to.z)
	boss["pose"] = "em_pe_falando"
	boss["talking"] = true
	if e.slot.is_empty() or e.phase != "fazendo":
		e.yaw = atan2(-to.x, -to.z)
		e.pose = "em_pe_falando"
	e.talking = true
	if personal:
		task.started = abs_min
		task.ate = abs_min + 7.0
		task.reply_at = abs_min + 2.8
		task.player_choice = true
		_boss_say(bonds.data.actions[aid][3])
		var answer := bonds.respond(e, aid, task)
		task.reply = answer.fala
		task.mood = answer.mood
		return
	var mins := float(a.get("minutos", 3))
	task["started"] = abs_min
	task["ate"] = abs_min + mins
	if task.has("fala"):
		_boss_say(str(task["fala"]))
	else:
		_boss_say(gtext(DB.line(str(a.get("fala_chefe", "")), rng).replace("{nome}", e.apelido), e.sexo == "f"))
	apply_boss_action(e, a, task, task.get("resposta", {}), was_working, was_slacking)


func apply_boss_action(e: Employee, a: Dictionary, task: Dictionary, override: Dictionary = {}, was_working := false, was_slacking := false) -> Dictionary:
	## Efeito de uma ação do chefe: no alvo, em quem viu ou ouviu, na fama e no caixa, e a reação.
	## `override` vem da conversa livre (NpcAI.chat): a reação já escolhida pela Dialogue, com a
	## fala pronta em "fala_texto". {"silencioso": true} aplica só os efeitos, sem reação.
	var aid := str(a["id"])
	var mins := float(a.get("minutos", 3))
	# efeito no alvo
	var ctx := _ctx(e)
	var n := e.vezes(aid, abs_min)
	ctx["vezes"] = float(n)
	var senses := perception.gather(layout, staff, e.pos, e.id) if a.get("publico", false) else {}
	var wit: Array[Employee] = []
	if not senses.is_empty():
		perception.record(senses, e.pos, abs_min, float(a.get("estilo", 0.0)) < 0)
		for id: String in senses:
			wit.append(by_id[id])
	ctx["testemunhas"] = float(wit.size())
	var mult := pow(float(a.get("repeticao", 1.0)), n)
	var delta: Dictionary = (a.get("alvo", {}) as Dictionary).duplicate()
	if aid == "mandar_trabalhar" and was_working and not was_slacking:
		delta = (a.get("injusto_se_trabalhando", {}) as Dictionary).duplicate()
		_feed("%s estava trabalhando e levou bronca mesmo assim." % e.apelido, "ruim", e.id)
	for tr: String in a.get("tracos", {}):
		var mods: Dictionary = a["tracos"][tr]
		for k: String in mods:
			delta[k] = float(delta.get(k, 0.0)) + (e.t(tr) - 0.5) * 2.0 * float(mods[k])
	for k: String in delta:
		e.add(k, float(delta[k]) * mult)
	e.registrar(aid, abs_min)
	goals.talked(e.id, aid)
	estilo = clampf(estilo + float(a.get("estilo", 0.0)) * 1.5, -100.0, 100.0)
	if a.has("dinheiro"):
		money += float(a["dinheiro"])
		report["custos"] = float(report["custos"]) - float(a["dinheiro"])
	if a.has("salario"):
		e.salario = roundf(e.salario * (1.0 + float(a["salario"])) / 10.0) * 10.0
	if a.get("promove", false):
		e.cargo = _promoted(e.cargo)
	# testemunhas
	for w: Employee in wit:
		var wd: Dictionary = (a.get("testemunhas", {}) as Dictionary).duplicate()
		for tr: String in a.get("testemunhas_tracos", {}):
			var mods: Dictionary = a["testemunhas_tracos"][tr]
			for k: String in mods:
				wd[k] = float(wd.get(k, 0.0)) + (w.t(tr) - 0.5) * 2.0 * float(mods[k])
		var saw: bool = senses[w.id] == "seen"
		for k: String in wd:
			w.add(k, float(wd[k]) * (1.0 if saw else 0.4))
		if saw:
			if float(w.rel(e.id)["amizade"]) > 30.0 and float(delta.get("humor", 0.0)) < -10.0:
				w.add("simpatia", -4)
			w.lembrar(day, "Viu você: %s com %s." % [str(a["nome"]).to_lower(), e.apelido])
		else:
			w.lembrar(day, "Ouviu uma conversa no escritório sem ver quem estava lá.")
	ai.on_boss_action(e, a, not wit.is_empty(), senses)
	rumors.after_boss(aid, e, senses.keys())
	social.feelings.after_manager(e, aid)
	if override.get("silencioso", false):
		return {}
	# reação
	var rc := override if not override.is_empty() else _pick_reaction(a, ctx)
	var text := str(a["nome"])
	if not rc.is_empty():
		for k: String in rc.get("efeitos", {}):
			e.add(k, float(rc["efeitos"][k]))
		var line := str(rc["fala_texto"]) if rc.has("fala_texto") else DB.line(str(rc.get("fala", "")), rng)
		_say(e, line)
		e.fala_ate = abs_min + mins + 2.0
		text = gtext(str(rc.get("texto", "")).replace("{nome}", e.apelido).replace("{cargo}", e.cargo), e.sexo == "f")
		_feed(text, _kind_for(float(a.get("estilo", 0.0))), e.id)
		_consequence(e, str(rc.get("consequencia", "")), task, a)
	if aid == "mandar_cafe" and coffee_order.get("state") == "solicitado":
		coffee_order["state"] = "recusado"
		coffee_order["reason"] = "%s recusou o pedido." % e.apelido
	e.lembrar(day, "%s: %s" % [str(a["nome"]), text])
	if a.get("demite", false) and not e.gone():
		_fire(e, true)
	return rc


func _spot_near_boss(e: Employee) -> Vector3:
	## Lugar livre ao lado do chefe para alguém vir falar com ele.
	var bp: Vector3 = boss["pos"]
	var to := e.pos - bp
	to.y = 0.0
	var dir := to.normalized() if to.length() > 0.05 else Vector3.BACK
	for ang: float in [0.0, 0.6, -0.6, 1.2, -1.2, PI]:
		var c := bp + dir.rotated(Vector3.UP, ang) * 1.05
		var cell := layout.to_cell(c)
		if layout.nav.is_in_boundsv(cell) and not layout.nav.is_point_solid(cell):
			return c
	return bp + dir * 1.05


func reveal_life(e: Employee, falar: bool) -> String:
	## O chefe descobre uma coisa da vida da pessoa que ainda não sabia. Devolve a chave.
	var unknown: Array = []
	for f: Array in e.life_facts(true):
		if not f[0] in e.conhecidos:
			unknown.append(f)
	if unknown.is_empty():
		return ""
	var f: Array = unknown[rng.randi() % unknown.size()]
	var key: String = f[0]
	e.conhecidos.append(key)
	e.add("simpatia", 1.5)
	_feed("Você ficou sabendo de %s: %s." % [e.apelido, str(f[1]).to_lower() if not key.begins_with("time") else str(f[1])], "info", e.id)
	if falar:
		var said := _life_line(e, key)
		if said != "":
			_say(e, said)
	return key


func _life_line(e: Employee, key: String) -> String:
	var v: Dictionary = e.vida
	if key.begins_with("gosto_"):
		var gd := e._detail("gostos", key.substr(6))
		var falas: Array = gd.get("fala", [])
		return e.g(str(falas[rng.randi() % falas.size()])) if not falas.is_empty() else ""
	if key.begins_with("mania_"):
		var md := e._detail("manias", key.substr(6))
		return e.g(str(md.get("eu", "")))
	match key:
		"estado_civil":
			var ec := e.g(str((DB.details.get("estado_civil", {}) as Dictionary).get(str(v.get("estado_civil", "")), "")))
			var partner := social.peers.partner(e)
			if partner != null:
				ec = "namoro com " + partner.apelido
			elif e.caso:
				ec = "estou namorando com você"
			var nf := int(v.get("filhos", 0))
			return "Eu? %s%s." % [ec[0].to_upper() + ec.substr(1) if ec != "" else "", ("" if nf == 0 else (", com um filho" if nf == 1 else ", com %d filhos" % nf))]
		"pet":
			var p: Dictionary = v.get("pet", {})
			return "Tenho %s, %s. É a alegria da casa." % [e._art(str(p.get("tipo", ""))), str(p.get("nome", ""))]
		"transporte":
			var tr := e._detail("transportes", str(v.get("transporte", "")))
			return e.g(str(tr.get("eu", "")))
		"time":
			var tm := str(v.get("time", ""))
			return "Futebol? Não ligo, não." if tm.begins_with("não") else "Sou %s até morrer." % tm
		"cafe":
			return "Meu café? %s." % str(v.get("cafe", "")).capitalize()
		"comida":
			return "Por um prato de %s eu faço hora extra." % str(v.get("comida", ""))
		"musica":
			return "No fone é %s o dia inteiro." % str(v.get("musica", ""))
	return ""


func _boss_say(text: String) -> void:
	boss["fala"] = text
	boss["fala_ate"] = abs_min + 4.0


func _kind_for(est: float) -> String:
	if est > 0.5:
		return "bom"
	if est < -0.5:
		return "ruim"
	return "info"


func _pick_reaction(a: Dictionary, ctx: Dictionary) -> Dictionary:
	var opts: Array = a.get("reacoes", [])
	var total := 0.0
	var ws: Array = []
	for r: Dictionary in opts:
		var w := maxf(0.0, formula(str(r.get("peso", "1")), ctx))
		ws.append(w)
		total += w
	if total <= 0.0:
		return opts[0] if not opts.is_empty() else {}
	var x := rng.randf() * total
	for i in opts.size():
		x -= float(ws[i])
		if x <= 0.0:
			return opts[i]
	return opts[-1]


func _witnesses(e: Employee) -> Array:
	var out: Array[Employee] = []
	for id: String in perception.gather(layout, staff, e.pos, e.id):
		out.append(by_id[id])
	return out


func _promoted(cargo: String) -> String:
	for pre: String in ["Estagiário", "Jovem aprendiz"]:
		if cargo.begins_with(pre):
			return "Assistente"
	if cargo.ends_with("sênior") or cargo.begins_with("Coordenador"):
		return "Coordenador(a) " + cargo.to_lower()
	if cargo.ends_with("júnior"):
		return cargo.replace("júnior", "pleno")
	return cargo + " sênior"


func _consequence(e: Employee, c: String, task: Dictionary, a: Dictionary) -> void:
	match c:
		"revela_capitulo":
			reveal_chapter(e)
			if rng.randf() < 0.5:
				reveal_life(e, false)
		"revela_vida":
			reveal_life(e, true)
		"revela_fofoca":
			_gossip(e)
		"vai_rh":
			task["depois"] = "visitar_rh"
		"queixa_rh":
			_complaint(e, false)
			task["depois"] = "visitar_rh"
		"assedio":
			if bonds.state(e).stage != "report":
				bonds._stage(e, "report")
			e.assedio += 1
			e.add_rel("_chefe", "amizade", -30)
			_complaint(e, true)
			task["depois"] = "visitar_rh"
		"processo":
			_lawsuit(e, "redução salarial ilegal", DB.cfg("rh.custo_processo", [35000, 120000]))
		"pede_demissao":
			task["depois"] = "embora"
			_quit(e, "pediu demissão depois de: " + str(a["nome"]).to_lower())
		"revida":
			for w: Employee in _witnesses(e):
				w.add("respeito", -3)
				w.add("medo", -2)
			e.add("medo", -6)
			estilo -= 0.5
			brawls.simmer(e)
		"chora":
			task["depois"] = "chora"
		"sai_cedo":
			e.sai_cedo = true
			task["depois"] = "embora"
		"hora_extra":
			e.hora_extra = true
			e.saida_h = float(_cfg_t.get("fecha", 20.0)) - 0.3
		"acelera":
			e.acelera_ate = abs_min + 150.0
			task["depois"] = "trabalhar"
		"vai_cafe":
			if _coffee_active() and coffee_order["employee"] == e.id:
				coffee_order["state"] = "aceito"
				task["depois"] = "entregar_cafe"
		"caso":
			if not e.caso:
				e.caso = true
				_feed("Rolou um clima entre você e %s." % e.apelido, "romance", e.id)
			e.atracao_chefe = clampf(e.atracao_chefe + 0.08, 0.0, 1.0)
		"encontro":
			e.caso = true
			e.encontros += 1
			e.atracao_chefe = clampf(e.atracao_chefe + 0.06, 0.0, 1.0)
			report["fatos"].append("Você saiu com %s depois do expediente." % e.apelido)
		"recusa_flerte":
			bonds._stage(e, "boundary")
			e.atracao_chefe = clampf(e.atracao_chefe - 0.1, 0.0, 1.0)
		"fim_caso":
			e.caso = false
			e.recusou = true
		"fim_caso_vinganca":
			e.caso = false
			e.recusou = true
			for o in active_staff():
				if o != e:
					o.add("respeito", -8)
					o.lembrar(day, "Ficou sabendo do seu caso com %s." % e.apelido)
			_feed("O escritório inteiro ficou sabendo do seu caso com %s." % e.apelido, "ruim", e.id)
			if e.t("etica") < 0.5 or rng.randf() < 0.4:
				_complaint(e, true)
		"confessa":
			for s: String in e.segredos_conhecidos:
				if not s in e.segredos_resolvidos:
					e.segredos_resolvidos.append(s)
					break
			e.lembrar(day, "Confessou o segredo. Dá justa causa se você quiser.")
		"demitido":
			pass


func reveal_chapter(e: Employee) -> bool:
	if e.capitulos_vistos >= e.capitulos.size():
		_feed("%s não tem mais nada a contar por enquanto." % e.apelido, "info", e.id)
		return false
	var ch: Dictionary = e.capitulos[e.capitulos_vistos]
	if float(e.estado["simpatia"]) < float(ch.get("simpatia", 0)):
		_feed("%s ainda não confia em você para falar de coisas pessoais." % e.apelido, "info", e.id)
		return false
	e.capitulos_vistos += 1
	e.lembrar(day, str(ch.get("texto", "")))
	_feed("%s contou: %s" % [e.apelido, ch.get("texto", "")], "historia", e.id)
	chapter_revealed.emit(e.id, str(ch.get("texto", "")))
	return true


func _gossip(src: Employee) -> void:
	var cands: Array = []
	for o in staff:
		if o == src or o.gone():
			continue
		for s: Dictionary in o.segredos:
			if not str(s["id"]) in o.segredos_conhecidos:
				cands.append([o, s])
	if cands.is_empty():
		_feed("%s disse que está tudo calmo demais." % src.apelido, "info", src.id)
		return
	var pick: Array = cands[rng.randi() % cands.size()]
	var o: Employee = pick[0]
	var s: Dictionary = pick[1]
	o.segredos_conhecidos.append(str(s["id"]))
	_feed("%s contou sobre %s: %s" % [src.apelido, o.apelido, s.get("texto", "")], "segredo", o.id)
	src.add_rel(o.id, "amizade", -5)


func _complaint(e: Employee, harassment: bool) -> void:
	e.queixas += 1
	report["queixas"] = int(report["queixas"]) + 1
	_feed("%s registrou queixa no RH%s." % [e.apelido, " por assédio" if harassment else ""], "ruim", e.id)
	var limit := int(DB.cfg("rh.queixas_para_processo", 2))
	if (harassment and e.assedio >= 2) or e.queixas >= limit:
		var rng_v: Array = DB.cfg("rh.multa_assedio", [60000, 180000]) if harassment else DB.cfg("rh.custo_processo", [35000, 120000])
		_lawsuit(e, "assédio sexual" if harassment else "assédio moral", rng_v)


func _lawsuit(e: Employee, motivo: String, faixa: Array) -> void:
	if e.processo:
		return
	e.processo = true
	var val := roundf(rng.randf_range(float(faixa[0]), float(faixa[1])) / 1000.0) * 1000.0
	processos.append({"quem": e.id, "nome": e.nome, "motivo": motivo, "valor": val, "dia": day + 3})
	reputacao = clampf(reputacao - 6.0, 0.0, 100.0)
	_feed("%s entrou com um processo trabalhista por %s. Pedido: R$ %s." % [e.apelido, motivo, _money(val)], "ruim", e.id)


func _quit(e: Employee, why: String) -> void:
	if e.gone():
		return
	report["saidas"].append("%s (%s)" % [e.nome, why])
	_feed("%s pediu demissão." % e.apelido, "ruim", e.id)
	_leave_staff(e, "demissionario")


func _fire(e: Employee, with_feed: bool, use_cause := true) -> void:
	if e.gone():
		return
	var just := use_cause and hr.has_cause(e)
	var cost := float(hr.rescission_estimate(e, just)["total"])
	money -= cost
	report["custos"] = float(report["custos"]) + cost
	report["saidas"].append("%s (demitido%s)" % [e.nome, ", justa causa" if just else ""])
	if with_feed:
		_feed("%s foi demitido(a). Rescisão: R$ %s." % [e.apelido, _money(cost)], "ruim", e.id)
	rumors.start("demissao", e.id, {"forca": 0.9, "sabem": perception.gather(layout, staff, e.pos, e.id).keys()})
	_leave_staff(e, "demitido")
	hr.dismissed.emit(e.id, cost)


func _leave_staff(e: Employee, status: String) -> void:
	var walk_out := e.present() and not day_over and status != "morto"
	e.status = status
	hr.admissions.erase(e.id)
	if status != "morto":
		_friends_react(e, "demitido" if status == "demitido" else "saiu")
	_release(e)
	e.slot = {}
	e.ocupado_chefe = false
	e.moving = false
	for colleague: Employee in staff:
		if colleague.mente.get("peer_partner") == e.id:
			colleague.mente.erase("peer_partner")
		if colleague.mente.get("peer_conflict", {}).get("other") == e.id:
			colleague.mente.erase("peer_conflict")
		if colleague.partner == e:
			_release(colleague)
			colleague.moving = false
	if (boss["task"] as Dictionary).get("alvo") == e.id:
		boss["moving"] = false
		_boss_release()
	if _coffee_active() and coffee_order["employee"] == e.id:
		_coffee_fail("%s saiu da equipe." % e.apelido)
	if walk_out:
		e.act = {"id": "ir_embora", "onde": "fora"}
		_route(e, layout.entrance)
	staff_left.emit(e.id)


func _friends_react(e: Employee, how: String) -> void:
	for o in active_staff():
		var am := float(o.rel(e.id)["amizade"])
		if am > 30.0:
			o.add("humor", -10)
			o.add("satisfacao", -6 if how == "demitido" else -4)
			if how == "demitido":
				o.add("simpatia", -8)
			o.lembrar(day, "Perdeu %s, de quem gostava." % e.apelido)
		elif am < -30.0:
			o.add("humor", 4)


# ------------------------------------------------------------------ projetos

func offer_stage_delegation(e:Employee,id:String)->String:
	var p:=project_by_id(id)
	if day_over or not _work_hours() or not pending_event.is_empty() or e.saida_h-hour<0.50:
		return "O expediente não permite assumir esta etapa agora."
	if p.is_empty():return "Selecione um projeto ativo primeiro."
	var why:=agency_flow.can_delegate(p,e,abs_min)
	if why!="":return why
	# Na Central, triagem/resolução exigem uma baia real e própria no salão.
	# Ocupação transitória não transfere a reserva; o colaborador aguarda sua vez.
	var spec:=agency_flow.phase(p)
	if company.id=="atendimento" and bool(spec.get("desk",false)):
		var station:=workstation_slot(e.mesa,"trabalhar")
		if station.is_empty() or station.get("room","")!=spec["room"]:
			return "Não tenho uma baia no salão para validar esta etapa."
	for other:Dictionary in projects:
		if agency_flow.delegation(other).get("actor","")==e.id:
			return "Já estou responsável por outra etapa delegada."
	agency_flow.delegate(p,e,day)
	e.registrar("assumir_etapa",abs_min)
	var reply:="%s assumiu %s em %s. O prazo do cliente não mudou." % [e.apelido,agency_flow.phase(p)["label"],p["nome"]]
	_feed(reply,"info",e.id)
	return ""

func _clear_stale_delegations()->void:
	if not agency_flow.allows_delegation():return
	for p:Dictionary in projects:
		# At most one live row per project, safe to drop on expiry/exit but not mid-validation.
		var row:=agency_flow.delegation(p)
		if row.is_empty() or not agency_flow.state(p)["pending"].is_empty():continue
		var owner:Employee=by_id.get(row["actor"])
		if owner!=null and not owner.gone() and day<=int(row["day"])+1:continue
		agency_flow.state(p).erase("delegation")
		agency_flow.forget(str(p["id"]))
		_feed("Delegação de %s encerrou sem validação. A equipe pode retomar a etapa." % p["nome"],"info","")

func _handoff_contact(e:Employee,p:Employee)->bool:
	var room:=layout.room_at(e.pos)
	return e.status=="presente" and p.status=="presente" and not e.moving and not p.moving and not e.ocupado_chefe and not p.ocupado_chefe and e.pos.distance_to(p.pos)<=2.6 and room!="" and layout.room_at(p.pos)==room and not OfficePerception._private_room(layout,room)

func _open_handoff(e:Employee,p:Employee)->Dictionary:
	if not _handoff_contact(e,p):return {}
	for project:Dictionary in projects:
		var row:=agency_flow.delegation(project)
		if row.is_empty() or row["actor"] not in [e.id,p.id]:continue
		var recipient:=p.id if row["actor"]==e.id else e.id
		if recipient not in row["briefed"] and row["briefed"].size()<agency_flow.MAX_BRIEFED:
			return {"project":project["id"],"stage":row["stage"],"owner":row["actor"],"recipient":recipient}
	return {}

func _commit_handoff(e:Employee,p:Employee,contact:Dictionary)->void:
	if contact.is_empty() or not _handoff_contact(e,p):return
	var project:=project_by_id(contact["project"])
	var row:=agency_flow.delegation(project)
	if row.is_empty() or row["stage"]!=contact["stage"] or row["actor"]!=contact["owner"] or contact["recipient"] in row["briefed"] or row["briefed"].size()>=agency_flow.MAX_BRIEFED:return
	row["briefed"].append(contact["recipient"])
	var owner:Employee=by_id[row["actor"]]
	var receiver:Employee=by_id[contact["recipient"]]
	_say(owner,"Assumi %s. Se o cliente pedir a validação, encaminhe para mim." % project["nome"])
	_feed("%s ficou a par da delegação de %s em conversa com %s." % [receiver.apelido,project["nome"],owner.apelido],"info",receiver.id)


func project_by_id(id: String) -> Dictionary:
	if id == "":
		return {}
	for p: Dictionary in projects:
		if p.get("id") == id:
			return p
	return {}


func _new_project(initial := false) -> Dictionary:
	var tpl: Array = company.get("projetos", [])
	var p: Dictionary = tpl[rng.randi() % tpl.size()] if not tpl.is_empty() else {"nome": "Projeto", "pontos": [200, 300], "prazo": [4, 6], "valor": [20000, 30000]}
	var cl: Array = company.get("clientes", ["Cliente"])
	var pts := rng.randf_range(float(p["pontos"][0]), float(p["pontos"][1]))
	var cap := _capacity()
	var prazo := int(rng.randi_range(int(p["prazo"][0]), int(p["prazo"][1])))
	# o prazo leva em conta a equipe que existe: com pouca gente, o cliente dá mais dias
	prazo = maxi(prazo, int(ceil(pts / maxf(cap * 0.6, 1.0))))
	_project_serial += 1
	var identity := "%s_%d_%d" % [str(company["id"]), int(rng.seed), _project_serial]
	return agency_flow.init_project({"id": identity, "nome": str(p["nome"]), "cliente": str(cl[rng.randi() % cl.size()]), "pontos": roundf(pts), "feito": 0.0,
		"prazo_dia": day + prazo + (1 if initial else 0), "valor": roundf(rng.randf_range(float(p["valor"][0]), float(p["valor"][1])) / 500.0) * 500.0})


# ------------------------------------------------------------------ eventos

func _check_events() -> void:
	if hour < 8.5 or hour > 19.0 or not pending_event.is_empty():
		return
	if bool(boss.get("offsite", false)):
		_checks_deferred_offsite = true
		return
	# Uma audiência que venceu não deve ficar para trás por causa de eventos editoriais.
	for p: Dictionary in processos:
		if int(p["dia"]) <= day and not p.get("aberto", false):
			p["aberto"] = true
			_lawsuit_event(p)
			return
	var g := global_vars()
	var evs := _event_originals.duplicate()
	# Array.shuffle() usa RNG global e quebrava reproduções com --seed.
	_shuffle_events(evs)
	for ev: Dictionary in evs:
		if not _event_eligible(ev, g) or _event_rng.randf() > float(ev.get("chance", 0.05)):
			continue
		var roles := _bind_roles(ev, g)
		if roles.is_empty() and not (ev.get("papeis", {}) as Dictionary).is_empty():
			continue
		_fire_event(ev, roles)
		return
	if _social_event_day == day or _event_social.is_empty() or _event_rng.randf() > SOCIAL_EVENT_CHECK_CHANCE:
		return
	var eligible: Array[Dictionary] = []
	for ev: Dictionary in _event_social:
		if _event_eligible(ev, g) and float(ev.get("chance", 0.0)) > 0.0:
			eligible.append(ev)
	# Só vincula papéis aos candidatos sorteados. Normalmente um, nunca todos a cada frame.
	for _attempt in mini(8, eligible.size()):
		var index := _weighted_event_index(eligible)
		if index < 0:
			break
		var ev: Dictionary = eligible.pop_at(index)
		var roles := _bind_roles(ev, g)
		if roles.is_empty() and not (ev.get("papeis", {}) as Dictionary).is_empty():
			continue
		_social_event_day = day
		_fire_event(ev, roles)
		return


func _event_eligible(ev: Dictionary, vars: Dictionary) -> bool:
	var id := str(ev["id"])
	if int(ev_cool.get(id, -999)) > day:
		return false
	var companies: Array = ev.get("empresa", [])
	if not companies.is_empty() and not str(company["id"]) in companies:
		return false
	var hr: Array = ev.get("horario", [8.5, 19.0])
	return hour >= float(hr[0]) and hour <= float(hr[1]) and (not ev.has("condicao") or formula(str(ev["condicao"]), vars) >= 0.5)


func _shuffle_events(events: Array) -> void:
	for i in range(events.size() - 1, 0, -1):
		var j := _event_rng.randi_range(0, i)
		var tmp: Dictionary = events[i]
		events[i] = events[j]
		events[j] = tmp


func _weighted_event_index(events: Array[Dictionary]) -> int:
	var total := 0.0
	for ev: Dictionary in events:
		total += float(ev.get("chance", 0.0))
	if total <= 0.0:
		return -1
	var sample := _event_rng.randf() * total
	for i in events.size():
		sample -= float(events[i].get("chance", 0.0))
		if sample <= 0.0:
			return i
	return events.size() - 1


func _fire_event(ev: Dictionary, roles: Dictionary) -> void:
	ev_cool[str(ev["id"])] = day + int(ev.get("cooldown", 2))
	_trigger(ev, roles)


func _bind_roles(ev: Dictionary, g: Dictionary) -> Dictionary:
	var roles: Dictionary = {}
	var papeis: Dictionary = ev.get("papeis", {})
	for role: String in papeis:
		var cands: Array = []
		for e in staff:
			if not e.present() or e.ocupado_chefe or e.status == "saindo":
				continue
			if e in roles.values():
				continue
			var c := _ctx(e)
			if roles.has("a"):
				var a: Employee = roles["a"]
				c["amizade_ab"] = float(a.rel(e.id)["amizade"]) / 100.0
				c["atracao_ab"] = float(a.rel(e.id)["atracao"]) / 100.0
				c["atracao_ba"] = float(e.rel(a.id)["atracao"]) / 100.0
			else:
				c["amizade_ab"] = 0.0
				c["atracao_ab"] = 0.0
				c["atracao_ba"] = 0.0
			var s := formula(str(papeis[role]), c)
			if s > 0.0:
				cands.append([s + _event_rng.randf() * 0.3, e])
		if cands.is_empty():
			return {}
		cands.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		roles[role] = cands[0][1]
	return roles


func _fill(text: String, roles: Dictionary, extra: Dictionary = {}) -> String:
	# gênero: cada "(a)" segue o papel citado antes dele; sem papel, segue o chefe
	if text.find("(a)") >= 0:
		var out := ""
		var fem := boss_fem()
		var i := 0
		while i < text.length():
			if text[i] == "{":
				var j := text.find("}", i)
				var key := text.substr(i + 1, j - i - 1).get_slice("_", 0) if j > 0 else ""
				if roles.has(key):
					fem = (roles[key] as Employee).sexo == "f"
			if text.substr(i, 3) == "(a)":
				out = gtext(out + "(a)", fem)
				i += 3
				continue
			out += text[i]
			i += 1
		text = out
	for r: String in roles:
		var e: Employee = roles[r]
		text = text.replace("{%s}" % r, e.apelido).replace("{%s_nome}" % r, e.nome).replace("{%s_cargo}" % r, e.cargo.to_lower())
	text = text.replace("{empresa}", str(company.get("nome", "")))
	for k: String in extra:
		text = text.replace("{%s}" % k, str(extra[k]))
	return text


func _trigger(ev: Dictionary, roles: Dictionary) -> void:
	var extra: Dictionary = {}
	var offer: Dictionary = {}
	if ev.get("gera_projeto", false):
		offer = _new_project()
		extra = {"projeto": offer["nome"], "cliente": offer["cliente"], "valor": "R$ " + _money(offer["valor"]), "prazo": "%d dias" % (int(offer["prazo_dia"]) - day)}
	var data := {"id": ev["id"], "titulo": _fill(str(ev.get("titulo", "")), roles, extra), "texto": _fill(str(ev.get("texto", "")), roles, extra),
		"roles": roles, "escolhas": [], "oferta": offer, "quem": roles.get("a", null).id if roles.has("a") else "",
		"cue": (ev.get("cue", {}) as Dictionary).duplicate()}
	for ch: Dictionary in ev.get("escolhas", []):
		if ch.has("requer") and formula(str(ch["requer"]), global_vars()) < 0.5:
			continue
		data["escolhas"].append({"texto": _fill(str(ch.get("texto", "")), roles, extra), "efeitos": ch.get("efeitos", []), "resultado": _fill(str(ch.get("resultado", "")), roles, extra)})
	if data["escolhas"].is_empty():
		_apply_event_effects(ev.get("efeitos", []), roles, offer)
		_feed(data["texto"], str(ev.get("tipo", "evento")), data["quem"])
		return
	pending_event = data
	event_ready.emit(data)


func choose(index: int) -> String:
	## O jogador escolheu uma opção do evento em aberto. Devolve o texto do resultado.
	if pending_event.is_empty():
		return ""
	var ev := pending_event
	pending_event = {}
	var ch: Dictionary = ev["escolhas"][clampi(index, 0, ev["escolhas"].size() - 1)]
	if ev.has("processo"):
		_settle(ev["processo"], int(index))
	ai.world.decision(ev, ch)
	_apply_event_effects(ch.get("efeitos", []), ev["roles"], ev.get("oferta", {}))
	if ch.has("fazer"):
		ch.fazer.call()
	var res := str(ch.get("resultado", ""))
	_feed("%s %s" % [ev["titulo"] + ":", res if res != "" else ch["texto"]], "evento", ev.get("quem", ""))
	return res


func _apply_event_effects(list: Array, roles: Dictionary, offer: Dictionary) -> void:
	for fx: Dictionary in list:
		if fx.has("dinheiro"):
			money += float(fx["dinheiro"])
			if float(fx["dinheiro"]) < 0:
				report["custos"] = float(report["custos"]) - float(fx["dinheiro"])
			else:
				report["receita"] = float(report["receita"]) + float(fx["dinheiro"])
		if fx.has("estilo"):
			estilo = clampf(estilo + float(fx["estilo"]), -100.0, 100.0)
		if fx.has("reputacao"):
			reputacao = clampf(reputacao + float(fx["reputacao"]), 0.0, 100.0)
		if fx.has("projeto") and not offer.is_empty():
			projects.append(offer)
		if fx.has("prazo"):
			for p: Dictionary in projects:
				p["prazo_dia"] = int(p["prazo_dia"]) + int(fx["prazo"])
				break
		if fx.has("progresso"):
			_progress(float(fx["progresso"]))
		var targets: Array = []
		var alvo := str(fx.get("alvo", ""))
		if alvo == "todos":
			targets = active_staff()
		elif roles.has(alvo):
			targets = [roles[alvo]]
		for e: Employee in targets:
			for k: String in fx.get("estado", {}):
				e.add(k, float(fx["estado"][k]))
			if fx.has("lembrar"):
				e.lembrar(day, _fill(str(fx["lembrar"]), roles))
			if fx.has("salario"):
				e.salario = roundf(e.salario * (1.0 + float(fx["salario"])) / 10.0) * 10.0
			if fx.has("consequencia"):
				var c := str(fx["consequencia"])
				match c:
					"pede_demissao":
						_quit(e, "evento")
					"demitir":
						_fire(e, true)
					"sai_cedo":
						e.sai_cedo = true
						_go_home(e)
					"segredo":
						for s: Dictionary in e.segredos:
							if not str(s["id"]) in e.segredos_conhecidos:
								e.segredos_conhecidos.append(str(s["id"]))
								_feed("Você descobriu: %s" % s.get("texto", ""), "segredo", e.id)
								break
					_:
						_consequence(e, c, {}, {"nome": "evento"})
		if fx.has("relacao"):
			var pair: Array = fx["relacao"]
			if roles.has(pair[0]) and roles.has(pair[1]):
				var a: Employee = roles[pair[0]]
				var b: Employee = roles[pair[1]]
				for k: String in ["amizade", "atracao"]:
					if fx.has(k):
						a.add_rel(b.id, k, float(fx[k]))
						b.add_rel(a.id, k, float(fx[k]))
				var delta := float(fx.get("amizade", 0.0))
				if delta != 0.0:
					social.feelings.after_pair(a, b, "dispute" if delta < 0 else "cooperation", social.runtime_day(day))


func _lawsuit_event(p: Dictionary) -> void:
	var val := float(p["valor"])
	pending_event = {"id": "audiencia", "titulo": "Audiência trabalhista", "processo": p, "quem": p["quem"],
		"texto": "Chegou o dia da audiência do processo de %s por %s. O pedido é de R$ %s. O advogado da empresa acha que um acordo sai por uns 55%%; se brigar, pode não pagar nada ou pagar tudo com correção." % [p["nome"], p["motivo"], _money(val)],
		"roles": {}, "oferta": {}, "escolhas": [
			{"texto": "Fazer acordo (R$ %s)" % _money(val * 0.55), "efeitos": [], "resultado": "Acordo fechado."},
			{"texto": "Brigar até o fim", "efeitos": [], "resultado": ""}]}
	event_ready.emit(pending_event)


func _settle(p: Dictionary, index: int) -> void:
	var val := float(p["valor"])
	processos.erase(p)
	if index == 0:
		money -= val * 0.55
		report["custos"] = float(report["custos"]) + val * 0.55
		return
	var lose_chance := 0.65 if str(p["motivo"]).begins_with("assédio") else 0.5
	if rng.randf() < lose_chance:
		var cost := val * 1.25
		money -= cost
		report["custos"] = float(report["custos"]) + cost
		reputacao = clampf(reputacao - 8.0, 0.0, 100.0)
		_feed("Você perdeu o processo de %s. Custou R$ %s com correção e honorários." % [p["nome"], _money(cost)], "ruim", p["quem"])
	else:
		_feed("A Justiça deu ganho de causa à empresa no processo de %s." % p["nome"], "bom", p["quem"])


# ------------------------------------------------------------------ fim do dia

func _end_day() -> void:
	breaks.cancel()
	visit.finish()
	confrontation._finish()
	response.finish()
	if not improv.active.is_empty():
		improv._finish()
	ai.dinner.finish_day()
	ai.life.finish_day()
	save_social()
	day_over = true
	_boss_release_service()
	if _coffee_active():
		_coffee_fail("O expediente acabou.")
	var closing_task: Dictionary = boss["task"]
	if closing_task.get("depois", "") == "visitar_rh" or closing_task.get("acao", "") == "mandar_rh":
		var person: Employee = by_id.get(closing_task.get("alvo", ""))
		if person != null and closing_task.has("ate"):
			person.ocupado_chefe = false
			person.talking = false
			_feed("Encaminhamento de %s interrompido: o expediente acabou." % person.apelido, "info", person.id)
		else:
			_rh_cancel_unheard(closing_task, "o expediente acabou.")
		boss["task"] = {}
		boss["talking"] = false
	for person: Employee in staff:
		if person.doing("visitar_rh"):
			_release(person)
			person.slot = {}
			person.moving = false
			_feed("Atendimento de %s interrompido: o expediente acabou." % person.apelido, "info", person.id)
	boss["coffee"] = {}
	var month_days := float(_cfg_t.get("dias_no_mes", 22))
	var wages := 0.0
	for e in staff:
		if e.gone():
			continue
		wages += e.salario / month_days
	money -= wages
	report["salarios"] = wages
	var fixed := float(company.get("custo_dia", 3000))
	money -= fixed
	report["custos"] = float(report["custos"]) + fixed
	# projetos atrasados: o cliente cancela no terceiro dia de atraso
	for p: Dictionary in projects.duplicate():
		var late := day - int(p["prazo_dia"])
		if late >= 0:
			report["atrasados"].append("%s (%s)" % [p["nome"], p["cliente"]])
		if late >= 3:
			agency_flow.forget(str(p["id"]))
			projects.erase(p)
			reputacao = clampf(reputacao - 8.0, 0.0, 100.0)
			_feed("%s cancelou o contrato de %s por atraso." % [p["cliente"], p["nome"]], "ruim", "")
	if projects.is_empty():
		projects.append(_new_project())
	# Um snapshot de resultado por pessoa, antes do descanso noturno. Vai no mesmo
	# marco do expediente; recarregar casa/relatório não recalcula nem duplica produção.
	report["staff_performance"] = []
	for person: Employee in staff:
		report["staff_performance"].append({"id":person.id, "name":person.apelido,
			"work_minutes":person.trabalho_min_hoje, "applied_points":person.produzido_hoje,
			"stress":person.estado.get("estresse",0.0), "left_early":person.sai_cedo,
			"overtime":person.hora_extra})
	# noite: descanso, a cabeça assenta, a satisfação anda
	var tyrant := clampf(-estilo / 100.0, -1.0, 1.0)
	for e in staff:
		if e.gone():
			e.moving = false
			continue
		if e.status == "hospital":
			continue
		e.status = "casa"
		e.add("energia", 60.0 - e.t("excessos") * 20.0)
		e.add("estresse", -14.0 + (6.0 if e.trabalho_min_hoje > 560 else 0.0))
		e.add("humor", (58.0 - float(e.estado["humor"])) * 0.45)
		e.add("bexiga", -100)
		e.add("fome", -100)
		var target := 55.0 + (e.v("simpatia") - 0.5) * 30.0 + (e.v("respeito") - 0.5) * 20.0 - tyrant * 18.0 - maxf(0.0, e.v("estresse") - 0.55) * 40.0 - (e.v("medo") - 0.3) * 15.0
		e.add("satisfacao", (target - float(e.estado["satisfacao"])) * 0.2)
		if e.caso and e.encontros == 0 and rng.randf() < 0.2:
			e.lembrar(day, "Esperou você chamar pra sair.")
		if e.v("satisfacao") < 0.14 and rng.randf() < 0.45 + (0.5 - e.t("lealdade")) * 0.4:
			report["saidas"].append("%s (pediu demissão por e-mail à noite)" % e.nome)
			_feed("%s mandou um e-mail à noite pedindo demissão." % e.apelido, "ruim", e.id)
			_leave_staff(e, "demissionario")
	report["dinheiro"] = money
	report["estilo"] = estilo
	report["reputacao"] = reputacao
	var gv := global_vars()
	report["humor"] = gv["media_humor"]
	report["satisfacao"] = gv["media_satisfacao"]
	report["projetos"] = projects.duplicate(true)
	goals.close_day(report)
	agency_flow.reset_shift()
	day_ended.emit(report)


func next_day() -> void:
	_boss_release_service()
	if _coffee_active():
		_coffee_fail("O expediente acabou.")
	boss["coffee"] = {}
	boss["coffee_sip_until"] = -1.0
	day += 1
	abs_min = ceilf(abs_min / 1440.0) * 1440.0
	# boss volta pra mesa
	var chair := layout.slot_of_owner("mesa_chefe", "chefe")
	if not chair.is_empty():
		boss["pos"] = chair["pos"]
		boss["yaw"] = chair["yaw"]
		boss["pose"] = "sentado_mesa"
		boss["sentado"] = true
		boss["moving"] = false
		boss["task"] = {}
	_start_day()


func save_social() -> void:
	if not company.is_empty():
		social.save_company(staff, day)


func style_label() -> String:
	if estilo > 45:
		return "Chefe dos sonhos"
	if estilo > 15:
		return "Chefe justo"
	if estilo > -15:
		return "Chefe imprevisível"
	if estilo > -45:
		return "Chefe linha-dura"
	return "Tirano"


static func _money(v: float) -> String:
	var neg := v < 0.0
	var s := str(int(roundf(absf(v))))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if neg else "") + s + out
