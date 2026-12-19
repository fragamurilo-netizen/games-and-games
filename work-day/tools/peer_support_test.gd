extends Node
## Casos reproduzíveis de apoio, revisão e autonomia nos três ambientes.
var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		push_error(what)


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		_witnesses(cid)
		_review(cid)
		_refusal(cid)
		_interruptions(cid)
		_routine(cid)
	print("Cooperação · falhas ", failed)
	get_tree().quit(1 if failed else 0)


func _fixture(cid: String) -> OfficeSim:
	var s := OfficeSim.new()
	s.setup(cid, "m", 24)
	s._next_check = INF
	s.hour = 10.0
	s.boss.offsite = true
	for e: Employee in s.staff:
		s._release(e)
		e.slot = {}
		e.status = "casa"
		e.moving = false
		e.chegada_h = 16.0
	for i in 3:
		var e := s.staff[i]
		e.status = "presente"
		e.act = DB.activities.trabalhar
		e.phase = "fazendo"
		e.act_left = 60.0
		e.pos = s.layout.room_center("O") + Vector3(i * 0.8, 0, 0)
		e.habilidade = 0.75
		e.tracos.empatia = 1.0
		e.estado.estresse = 35
		e.estado.medo = 10
		e.relacoes.clear()
	return s


func _witnesses(cid: String) -> void:
	var s := _fixture(cid)
	var target := s.staff[0]
	var helper := s.staff[1]
	var heard := s.staff[2]
	helper.yaw = -PI * 0.5
	heard.yaw = PI * 0.5
	helper.rel(target.id).amizade = 65.0
	heard.rel(target.id).amizade = 90.0
	var before := helper.act
	s.apply_boss_action(target, DB.boss_actions.humilhar, {}, {"silencioso": true})
	check(s.perception.reaction(heard.id, s.abs_min).get("sense") == "heard", cid + " testemunha auditiva")
	check(not heard.mente.has("check_in") and NpcMind.episodes(heard).is_empty(), cid + " privacidade")
	check(helper.mente.get("check_in", {}).get("other") == target.id and helper.act == before, cid + " intenção sem interrupção")
	target.slot = {"tag": "rh"}
	s.ai.prepare_decision(helper)
	check(not s.ai.preferred_peer(helper, target), cid + " atendimento privado")
	target.slot = {}
	s.ai.prepare_decision(helper)
	check(s._best_partner(helper) == target and s.ai.decide_bonus(helper, "conversar") > 1.0, cid + " querer apoiar")
	s._start(helper, DB.activities.conversar)
	check(helper.moving and helper.partner == target and helper.pose == "andar", cid + " deslocamento")
	var old_stress := target.v("estresse")
	var activity := str(DB.activities.conversar.nome)
	var seen_action := false
	for tick in 28:
		s.tick(0.5)
		if helper.doing("conversar") and helper.act.nome != activity:
			seen_action = true
		if s.social.completed:
			break
	check(seen_action and DB.activities.conversar.nome == activity, cid + " ação no perfil individual")
	check(s.social.recent_help(target.id, helper.id, s.day) == "support" and target.v("estresse") < old_stress, cid + " apoio presencial")
	check(s.social.recent_help(helper.id, target.id, s.day).is_empty(), cid + " direção do apoio")
	check(not s.social.available(helper, target, s.abs_min), cid + " intervalo do par")
	check(s.social.recent_help(target.id, helper.id, s.day + 4).is_empty(), cid + " lembrança envelhece")


func _review(cid: String) -> void:
	var s := _fixture(cid)
	var junior := s.staff[0]
	var senior := s.staff[1]
	var busy := s.staff[2]
	junior.habilidade = 0.18
	junior.tracos.orgulho = 0.1
	senior.habilidade = 0.9
	busy.habilidade = 1.0
	busy.ocupado_chefe = true
	s.ai.prepare_decision(junior)
	check(s._best_partner(junior) == senior, cid + " escolha de mentor disponível")
	var line := s.social.begin(junior, senior, 1, 0.0, "", 0.0)
	check(line != "" and s.social.active[junior.id].kind == "review", cid + " conversa de revisão")
	check(is_equal_approx(s.ai.on_work(junior, 1.0), 1.0), cid + " sem efeito ao iniciar")
	s.social.advance(junior, senior, 1, 2.5)
	s.social.advance(junior, senior, 1, 5.0)
	s.abs_min = 5.0
	var boost := s.ai.on_work(junior, 1.0)
	s.abs_min += 30
	var half := s.ai.on_work(junior, 1.0)
	s.abs_min += 40
	check(boost > half and half > 1.0 and is_equal_approx(s.ai.on_work(junior, 1.0), 1.0), cid + " benefício progressivo")
	s.ai.prepare_decision(junior)
	check(not junior.mente.has("peer_plan"), cid + " sem repetir revisão no turno")
	var remembered := s.social.recent_help(junior.id, senior.id, s.day)
	check(remembered == "review" and float(junior.rel(senior.id).get("respeito_profissional", 0.0)) > 0.0, cid + " memória profissional")
	var restored := OfficeSocial.new()
	restored.records = JSON.parse_string(JSON.stringify(s.social.records))
	check(restored.recent_help(junior.id, senior.id, 2) == "review", cid + " registro preservado em JSON")
	var typed := "O que você acha d%s %s?" % ["a" if senior.sexo == "f" else "o", senior.apelido]
	var turn := s.ai.dialogue.talk(junior, typed)
	check(turn.intencao == "perguntar_colega" and turn.ato == "remember_review" and not str(turn.fala).contains("{"), cid + " recordação na conversa " + str(turn.ato))


func _refusal(cid: String) -> void:
	var s := _fixture(cid)
	var junior := s.staff[0]
	var senior := s.staff[1]
	junior.habilidade = 0.1
	junior.tracos.orgulho = 0
	senior.estado.estresse = 100
	s.staff[2].act = {"id": OfficeSim.COFFEE_CARRY}
	s.ai.prepare_decision(junior)
	check(not s.social.available(junior, s.staff[2], s.abs_min), cid + " café protegido")
	s.social.begin(junior, senior, 1, 0.0, "", 0.0)
	s.social.advance(junior, senior, 1, 2.5)
	s.social.advance(junior, senior, 1, 5.0)
	check(not junior.mente.has("reviewed_at") and s.social.recent_help(junior.id, senior.id, 1).is_empty(), cid + " recusa sem bônus")
	check(float(junior.rel(senior.id).amizade) == 0.0, cid + " recusa sem afinidade artificial")


func _interruptions(cid: String) -> void:
	var s := _fixture(cid)
	var junior := s.staff[0]
	var senior := s.staff[1]
	junior.habilidade = 0.12
	junior.tracos.orgulho = 0.0
	s.staff[2].moving = true
	s.ai.prepare_decision(junior)
	check(s.ai.preferred_peer(junior, senior), cid + " revisão prevista")
	s.social.begin(junior, senior, 1, 0.0, "", 0.0)
	s.social.advance(junior, senior, 1, 2.5)
	s.social.interrupted(junior.id)
	check(s.social.advance(junior, senior, 1, 5.0).is_empty() and not junior.mente.has("reviewed_at"), cid + " interrupção sem bônus")
	s.boss.offsite = false
	s.boss.pos = s.layout.room_center("O")
	var idea: Dictionary = s.ai.data.iniciativas[0]
	check(s.ai._approach(senior, idea), cid + " iniciativa em local aberto")
	s.boss.pos = s.layout.room_center("B")
	s.ai._approach_update(senior, 0.5)
	check(not senior.mente.has("abordagem") and not s.ai._approach(senior, idea), cid + " respeitar área privada")
	junior.mente.agenda = [{"atividade": "cafe", "hora": 11.0, "feito": false, "janela": 0.75, "bonus": 1.0}]
	s.ai.on_start(junior, "cafe")
	check(not junior.mente.agenda[0].feito, cid + " café anterior não antecipa compromisso")
	s.hour = 11.35
	s.ai.on_start(junior, "cafe")
	check(junior.mente.agenda[0].feito, cid + " compromisso cumprido na janela")


func _routine(cid: String) -> void:
	var s := OfficeSim.new()
	s.setup(cid, "m", 777)
	s._next_check = INF
	for tick in 1800:
		s.tick(0.5)
		if s.day_over:
			break
	var reviewed := 0
	for who: String in s.social.records:
		for row: Dictionary in s.social.records[who]:
			if row.kind == "review" and row.get("received", false):
				reviewed += 1
	check(s.day_over and s.social.completed > 0, cid + " fechar expediente")
	check(reviewed > 0, cid + " revisão espontânea por simulação")
	print(cid, " · conversas concluídas ", s.social.completed, " · revisões na memória ", reviewed)
