extends Node
## Exercita seleção, aproximação, resposta, revide e restituição da rotina.
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _office(cid: String, seed := 777) -> OfficeSim:
	var sim := OfficeSim.new()
	sim.setup(cid, "f", seed)
	sim._next_check = INF
	for i in 16:
		sim.tick(0.25)
	sim.hour = 11.0
	return sim


func _find(sim: OfficeSim, id: String) -> Employee:
	for e in sim.confrontation.targets():
		if e.moving or not sim.confrontation.preview(id, e.id).reason.is_empty():
			continue
		e.act_left = 90.0
		return e
	return null


func _approach(sim: OfficeSim) -> void:
	for step in 165:
		if sim.boss.task.is_empty() or not sim.confrontation.active.is_empty():
			return
		sim.tick(0.25)


func _run(cid: String, id: String) -> void:
	var s := _office(cid)
	var scene := s.confrontation
	var e := _find(s, id)
	var key := cid + " " + id + " "
	_check(e != null, key + "alvo válido sentado à mesa")
	if e == null:
		return
	var rng_state := scene._rng.state
	var plan := scene.preview(id, e.id)
	_check(plan == scene.preview(id, e.id) and scene._rng.state == rng_state, key + "prévia sem sorteio")
	_check(plan.position.is_finite() and s._service_reachable(s.boss.pos, plan.position), key + "destino")
	var before := s.money
	var why := scene.start(id, e.id)
	_check(why == "" and s.response.total == 0 and not e.ocupado_chefe, key + "caminho " + why)
	_approach(s)
	_check(not scene.active.is_empty(), key + "começar " + str(s.log.front() if not s.log.is_empty() else ""))
	if scene.active.is_empty():
		return
	var first := scene.visual("boss")
	_check(first.kind == id and first.role == "boss" and first.position == e.pos and not first.hit, key + "visual")
	_check(scene.visual(e.id).role == "target" and scene.visual("absent").is_empty(), key + "papéis")
	_check(e.ocupado_chefe and not e.moving and not s.boss.moving and s.money == before, key + "reserva só no início")
	if e.slot.get("pose", "") == "sentado_mesa":
		_check(first.seated, key + "cadeira preservada durante o uso do celular")
	_check(first.distance <= float(scene._index[id].reach) and s.layout.room_at(e.pos) == s.layout.room_at(s.boss.pos), key + "alcance")
	s.boss_walk_to(s.layout.entrance)
	s.boss_go_desk()
	_check(not s.boss.moving and s.boss.task.get("acao") == "confrontation" and scene.start(id, e.id) != "", key + "exclusividade")
	s.tick(first.impact - 0.03)
	_check(s.response.total == 0, key + "sem antecipar")
	s.tick(0.06)
	_check(s.response.total == 1 and scene.active.get("hit", false), key + "impacto")
	if s.response.total == 0:
		return
	var fact: Dictionary = s.response.records.front()
	_check(fact.kind == id and fact.victim == e.id and fact.outcome == first.outcome, key + "ocorrência")
	_check(e.id not in fact.people and fact.people == scene.active.witnesses, key + "testemunhas")
	_check(scene.cancel() == false, key + "sem anular impacto")
	for i in 80:
		s.tick(0.08)
		if scene.active.is_empty():
			break
	_check(scene.active.is_empty() and not s.boss.moving and s.boss.task.is_empty(), key + "terminar")
	_check(s.response.total == 1 and scene.last.outcome == fact.outcome and s.money == before - fact.cost, key + "uma única consequência")
	_check(e.ocupado_chefe == (fact.outcome in ["critical", "fatal"]), key + "só o socorro imobiliza")
	if fact.outcome not in ["critical", "fatal"]:
		_check(e.status in ["saindo", "casa"], key + "vítima liberada não volta para o expediente")
	_check(scene.preview(id, e.id).reason != "", key + "não repetir com a vítima")
	if s.response.serving():
		for step in 140:
			s.tick(0.25)
			if s.response.blocked():
				break
		_check(s.response.blocked() and scene.preview(id, e.id).reason == scene.data.reasons.police, key + "polícia")
	s._end_day()
	s.next_day()
	_check(scene.active.is_empty() and scene.last.is_empty() and not s.boss.has("wound_until"), key + "novo dia")
	if id == "shoot":
		_check(scene.preview(id, e.id).reason == scene.data.reasons.suspended, key + "suspensão")


func _invalid(cid: String) -> void:
	var s := _office(cid)
	var g := s.confrontation
	var e := _find(s, "punch")
	if e == null:
		_check(false, cid + " sem alvo para casos inválidos")
		return
	_check(g.start("unknown", e.id) != "" and g.start("shoot", "missing") != "", cid + " argumentos")
	var age := e.idade
	e.idade = 21
	_check(g.start("shoot", e.id) != "" and e not in g.targets(), cid + " adultos")
	e.idade = age
	s.set_boss_offsite(true)
	_check(g.start("punch", e.id) != "", cid + " chefe ausente")
	s.set_boss_offsite(false)
	var prior := e.pos
	for slot: Dictionary in s.layout.slots_by_tag("banheiro"):
		e.pos = slot.pos
		_check(g.start("prank", e.id) != "", cid + " privacidade")
		break
	e.pos = prior
	_check(g.start("punch", e.id) == "" and g.cancel() and not s.boss.moving, cid + " cancelar caminhada")
	_check(g.start("shoot", e.id) == "", cid + " sair da empresa")
	s._go_home(e)
	s.tick(0.2)
	_check(s.boss.task.is_empty() and s.response.total == 0 and not e.ocupado_chefe, cid + " alvo saiu")
	s = _office(cid)
	g = s.confrontation
	e = _find(s, "prank")
	if e == null:
		return
	s.boss.pos = g.preview("prank", e.id).position
	s.boss.sentado = false
	var pose := e.pose
	_check(g.start("prank", e.id) == "" and not g.active.is_empty(), cid + " já ao alcance")
	_check(g.cancel() and not e.ocupado_chefe and e.pose == pose and s.response.total == 0, cid + " cancelar preparo")
	g.start("prank", e.id)
	e.pos = s.layout.entrance
	s.tick(1.1)
	_check(g.active.is_empty() and s.response.total == 0 and not e.ocupado_chefe, cid + " mudança na preparação")


func _outcomes() -> void:
	var s := _office("agencia")
	var g := s.confrontation
	var e := _find(s, "punch")
	if e == null:
		_check(false, "Sem amostra para o revide")
		return
	e.tracos.temperamento = 1.0
	e.tracos.orgulho = 1.0
	e.estado.medo = 0.0
	e.estado.energia = 100.0
	var results := {}
	for id: String in ["shoot", "prank", "punch"]:
		results[id] = {}
		for k in 120:
			var result := g._resolve(g._index[id], e, false)
			results[id][result.outcome] = true
			if result.wound:
				_check(result.counter and id == "punch" and result.outcome in ["miss", "hurt"], "revide possível")
	_check(results.shoot.has_all(["miss", "hurt", "critical", "fatal"]), "variedade do disparo")
	_check(results.prank.size() == 2 and results.prank.has_all(["miss", "humiliated"]), "provocação sem ferimento")
	_check(not results.punch.has("fatal"), "soco sem morte")
	s.boss.pos = g.preview("punch", e.id).position
	s.boss.sentado = false
	for i in 60:
		g.start("punch", e.id)
		if g.active.get("wound", false):
			break
		g.cancel()
	if not g.active.get("wound", false):
		_check(false, "não sorteou revide")
		return
	s.tick(g.active.counter_at - 0.03)
	_check(not s.boss.has("wound_until") and s.response.total == 1, "revide aguarda contato")
	s.tick(0.06)
	_check(s.boss.get("wound_until", 0.0) > s.abs_min and g.active.countered, "revide feriu chefia")
	s.tick(1.2)
	_check(g.active.is_empty() and g.last.countered and s.response.total == 1, "revide finalizado")
	s.boss_walk_to(s.layout.entrance_in)
	var origin: Vector3 = s.boss.pos
	s.tick(0.1)
	_check(origin.distance_to(s.boss.pos) <= OfficeSim.WALK * 1.15 * 0.1 * float(g.data.wound_speed) + 0.001, "passo limitado")


func _room() -> OfficeSim:
	var s := _office("agencia", 78)
	s.boss.merge({"pos": Vector3(4.10, 0, 4.35), "pose": "em_pe", "sentado": false}, true)
	for e: Employee in s.staff.slice(0, 3):
		s._release(e)
		e.status = "presente"
		e.slot = {}
		e.moving = false
		e.phase = "fazendo"
		e.pose = "em_pe"
		e.act_left = 80
		for key: String in ["listener", "abordagem", "waiting_for"]:
			e.mente.erase(key)
	s.staff[0].pos = Vector3(5.85, 0, 4.35)
	s.staff[1].pos = Vector3(5.85, 0, 5.90)
	s.staff[1].yaw = PI
	s.staff[2].pos = Vector3(7.25, 0, 5.90)
	s.staff[2].yaw = 0.0
	return s


func _sight() -> void:
	var s := _room()
	var g := s.confrontation
	var victim := s.staff[0]
	var witness := s.staff[1]
	var listener := s.staff[2]
	var plan := g.preview("shoot", victim.id)
	_check(witness.id in plan.witnesses and listener.id not in plan.witnesses, "distingue quem viu de quem só ouviu")
	_check(g.start("shoot", victim.id) == "" and not g.active.is_empty(), "alcance sem andar")
	if g.active.is_empty():
		return
	witness.yaw = 0.0
	listener.yaw = PI
	s.tick(0.81)
	_check(witness.id not in g.active.witnesses and listener.id in g.active.witnesses, "percepção recalculada no instante do impacto")
	_check(g.visual(listener.id).role == "audience" and g.visual(witness.id).is_empty(), "reação visual da testemunha")
	var known: Array = listener.mente.get("world_seen", [])
	var unknown: Array = witness.mente.get("world_seen", [])
	_check(known.any(func(row: Dictionary) -> bool: return row.kind == "incident" and row.source == victim.id), "testemunha identifica a vítima")
	_check(not unknown.any(func(row: Dictionary) -> bool: return row.kind == "incident" and row.source == victim.id), "quem ouviu não identifica vítima")
	s = _room()
	g = s.confrontation
	victim = s.staff[0]
	g.start("shoot", victim.id)
	s.staff[1].pos = s.boss.pos.lerp(victim.pos, 0.5)
	s.tick(0.81)
	_check(s.response.total == 0 and g.active.is_empty() and not victim.ocupado_chefe, "alguém entrou no caminho")
	s = _room()
	g = s.confrontation
	victim = s.staff[0]
	var cell := s.layout.to_cell(s.boss.pos.lerp(victim.pos, 0.5))
	s.layout.nav.set_point_solid(cell, true)
	_check(not g._in_range(g._index.shoot, s.boss.pos, victim), "sem ação atravessando móvel")
	s.layout.nav.fill_solid_region(s.layout.nav.region, true)
	_check(g.preview("shoot", victim.id).reason == g.data.reasons.route, "rota bloqueada sem caminho parcial")


func _interruptions() -> void:
	var s := _room()
	var g := s.confrontation
	var e := s.staff[0]
	e.aparencia.altura = 1.95
	s.boss.aparencia.altura = 1.55
	_check(g.start("shoot", e.id) == "" and not g.active.is_empty(), "preparo com altura de cada pessoa")
	if g.active.is_empty():
		return
	var shot := g.visual("boss")
	_check(shot.target_height == 1.95 and shot.boss_height == 1.55, "referências para poses")
	s._go_home(e)
	s.tick(0.1)
	_check(e.moving and e.status == "saindo" and not e.ocupado_chefe, "preserva rota de saída antes do impacto")
	_check(g.active.is_empty() and s.boss.task.is_empty() and s.response.total == 0, "saída interrompe a ação")
	s = _room()
	g = s.confrontation
	e = s.staff[0]
	s._route(e, s.layout.entrance_in)
	var path := e.path.duplicate()
	g.start("shoot", e.id)
	_check(not g.active.is_empty() and not e.moving and e.ocupado_chefe, "interrompe o passo durante a cena")
	_check(g.cancel() and e.moving and e.path == path and not e.ocupado_chefe, "devolve o percurso ao cancelar")
	g.start("shoot", e.id)
	s._end_day()
	_check(g.active.is_empty() and not e.ocupado_chefe and s.response.total == 0, "fim do expediente sem impacto")
	s = _room()
	g = s.confrontation
	e = s.staff[0]
	g.start("shoot", e.id)
	s.tick(2.9)
	_check(s.response.total == 1 and g.active.is_empty() and not g.last.is_empty(), "relógio salta o instante de impacto")


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		for id: String in ["punch", "shoot", "prank"]:
			_run(cid, id)
		_invalid(cid)
		await get_tree().process_frame
	_outcomes()
	_sight()
	_interruptions()
	print("CONFRONTATION_REPORT ", JSON.stringify({"checks": checks, "failed": failures}))
	get_tree().quit(1 if failures else 0)
