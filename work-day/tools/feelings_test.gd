extends Node
## Interações com memória por par, consentimento, efeito das decisões e recuperação.
var failures := 0
var checks := 0


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		_test(cid)
		await get_tree().process_frame
	print("Sentimentos · %d verificações · %d falhas" % [checks, failures])
	get_tree().quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _test(cid: String) -> void:
	var sim := OfficeSim.new()
	sim.setup(cid, "f", 777)
	var social := sim.social
	var feelings := social.feelings
	var a := sim.staff[0]
	var b := sim.staff[1]
	for who: Employee in [a, b]:
		who.vida.estado_civil = "solteiro"
		who.vida.gostos = ["corrida"]
		who.estado.estresse = 15
		who.estado.medo = 8
		who.estado.respeito = 86
		who.estado.simpatia = 84
		who.relacoes.clear()
		who.mente.erase("peer_plan")
		who.mente.erase("peer_partner")
		who.mente.erase("boss_bond")
		who.tracos.romantismo = 0.8
	var ab := a.rel(b.id)
	var ba := b.rel(a.id)
	ab.atracao = 75
	ab.amizade = 45
	ba.atracao = 0
	ba.amizade = -25
	_check(feelings.read(a, b).interest > 0.3 and feelings.read(b, a).interest == 0, "Interesse sem reciprocidade")
	_check(feelings.label(feelings.read(a, b).sympathy) == "Simpatia" and feelings.label(feelings.read(b, a).sympathy) == "Antipatia", "Opiniões distintas")
	_check(social.peers.response(a, b, "peer_flirt") == "not_interested", "Atração unilateral não basta")
	ba.atracao = 80
	ba.amizade = -78
	_check(feelings.label(feelings.read(b, a).sympathy) == "Ódio" and social.weighted_partner(b, a, 0) < -1.0, "Hostilidade afasta")
	ba.amizade = 25
	_check(social.peers.response(a, b, "peer_flirt") == "peer_flirt", "Interesse recíproco")
	b.estado.estresse = 94
	_check(feelings.read(b, a).attraction > 0.7 and feelings.read(b, a).interest == 0, "Estresse altera disposição imediata")
	b.estado.estresse = 12
	b.vida.estado_civil = "casado"
	_check(feelings.read(a, b).interest == 0 and feelings.read(b, a).interest == 0, "Respeitam compromissos")
	b.vida.estado_civil = "solteiro"
	var first := social.begin(a, b, 1, 1, "", 0)
	_check(not first.is_empty(), "Conversa iniciada")
	social.interrupted(a.id)
	_check(ab.atracao == 75 and not ab.has("impressions"), "Sem ganho se a conversa for interrompida")
	social.begin(a, b, 1, 51, "", 0)
	social.advance(a, b, 1, 54)
	social.advance(a, b, 1, 57)
	_check(ab.atracao > 75 and ba.atracao > 80, "Gosto compartilhado aproxima")
	var before := float(ab.atracao)
	feelings.after_pair(a, b, "common_interest", 1)
	_check(ab.atracao == before and ab.impressions.size() == 1, "Repetição sem bônus")
	for day in range(2, 9):
		feelings.after_pair(a, b, "peer_friend", day)
	_check(ab.impressions.size() == int(feelings.rules.history) and ab.impressions[0].day == 8, "Memória limitada por par")
	_check(feelings.read(a, b).sympathy != feelings.read(b, a).sympathy, "Traços regulam cada resposta")
	var hud := Hud.new()
	add_child(hud)
	hud.bind(sim)
	hud.show_person(a.id)
	hud._profile_tabs.current_tab = 2
	var target: OptionButton = hud._panel_box.find_child("RelationshipTarget", true, false)
	_check(target != null and target.item_count == sim.active_staff().size(), "Ficha acessa toda a equipe")
	for i in target.item_count:
		if target.get_item_metadata(i) == b.id:
			target.select(i)
			target.item_selected.emit(i)
	var details: Control = hud._panel_box.find_child("Sentiments", true, false)
	_check(details.get_child(0).text.contains(a.apelido) and details.get_child(2).text.begins_with(b.apelido), "Comparação em dois sentidos")
	_check(details.get_child(4).text.contains("Dia 8"), "Histórico na ficha")
	hud.queue_free()
	a.atracao_chefe = 0.62
	_check(feelings.player(a).interest == 0, "Não inventa interesse do jogador")
	sim.bonds.respond(a, "flertar", {})
	_check(feelings.player(a).interest > 0 and feelings.read(a).interest > 0, "Chefia e NPC expressam interesse")
	var previous := a.atracao_chefe
	sim.apply_boss_action(a, DB.boss_actions.humilhar, {}, {"silencioso": true})
	_check(a.atracao_chefe < previous, "Humilhação reduz atração")
	sim.bonds.respond(a, "set_boundary", {})
	_check(feelings.player(a).interest == 0 and feelings.read(a).interest == 0, "Limite da chefia respeitado")
	ab.boundary = true
	ba.blocked = true
	_check(not social.available(a, b, 999) and social.begin(a,b,8,999,"",0).is_empty(), "Bloqueio bilateral")
	var unsure := sim.staff[2]
	sim.bonds.state(unsure).stage = "ambiguous"
	unsure.mente.peer_conflict = {"other": b.id}
	b.mente.peer_conflict = {"other": unsure.id, "mediation": true}
	# A memória recente global já não inclui esse par.
	social.records.clear()
	social._company = "test_feelings_" + cid
	social._persist = true
	_check(social.save_company(sim.staff, 8), "Salva vínculos no arquivo de teste")
	var reload := OfficeSim.new()
	reload.setup(cid, "f", 777)
	reload.social._company = social._company
	reload.social._persist = true
	reload.social.load_company(reload.staff)
	var same: Employee = reload.by_id[a.id]
	var peer: Employee = reload.by_id[b.id]
	_check(same.rel(b.id).impressions.size() == 4 and same.rel(b.id).impressions[0].day == 8, "Histórico não some com a fila global")
	_check(reload.social.feelings.read(same, peer).blocked and same.recusou and same.mente.boss_bond.stage == "boundary", "Limites sobrevivem à recarga")
	_check(is_equal_approx(same.atracao_chefe, a.atracao_chefe) and is_equal_approx(same.rel(b.id).atracao, ab.atracao), "Atração preservada")
	var pending: Employee = reload.by_id[unsure.id]
	_check(reload.bonds.visible(pending, "ask_out"), "Dúvida ainda pode ser esclarecida")
	_check(peer.mente.peer_conflict.mediation and not pending.mente.peer_conflict.mediation, "Mediação preservada em cada direção")
