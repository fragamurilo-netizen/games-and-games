extends Node
## Exercita o jogo completo, do convite no chat à lembrança no dia seguinte.
var count := 0
var failed := 0


func check(ok: bool, key: String) -> void:
	count += 1
	if not ok:
		push_error(key)
		failed += 1


func ready_person(s: OfficeSim, e: Employee) -> void:
	s._release(e)
	e.status = "presente"
	e.pos = s.layout.room_center("O")
	e.act = DB.activities.trabalhar
	e.moving = false
	e.vida.estado_civil = "solteiro"
	e.mente.erase("abordagem")
	e.mente.erase("peer_partner")
	e.atracao_chefe = 0.89
	e.tracos.romantismo = 0.83
	e.estado.merge({"simpatia":90,"estresse":20,"medo":5,"respeito":80,"fome":0,"bexiga":5},true)
	s.boss.pos = e.pos + Vector3.RIGHT*0.6
	s.boss.sentado = false


func _ready() -> void:
	for i in 3:
		await _company(["agencia","advocacia","atendimento"][i],i)
	await get_tree().create_timer(0.23).timeout
	print("Encontros · ",count," verificações · ",failed," falhas")
	get_tree().quit(1 if failed else 0)


func _company(cid: String, choice: int) -> void:
	var g: Node = load("res://scripts/game.gd").new()
	add_child(g)
	g.set_process(false)
	g._start(cid)
	var s: OfficeSim = g.sim
	s._next_check = INF
	s.hour = 11
	var e := s.staff[0]
	ready_person(s,e)
	var chat := OfficeGameChat.new()
	chat.setup(g.desk_state.pc, e.id)
	var dates := s.bonds.dates
	var personal: Array = DB._read("ia/chat_panel.json",{}).topics[4]
	var ask := chat.respond("Quer sair comigo?")
	check(ask.intent == "sair_junto" and dates.available(), "convite " + cid + str(ask))
	check(chat.respond("E o nosso encontro?").reply.contains("Largo"), "bistrô no chat")
	check(dates.data.dismiss in chat.personal_suggestions(personal), "sugestão de desmarcar visível")
	check(not s.ai.dinner._invite(s.staff[-1]), "apenas um compromisso")
	if choice == 2:
		check(chat.respond("Desmarcar o encontro").effect != "" and not dates.available(), "desmarcar no chat")
	chat.close()
	s._end_day()
	var go: Button = g.hud.find_child("GoToDate", true, false)
	if choice == 0 and go != null:
		go.pressed.emit()
		var scene: CanvasLayer = g.dinner_visit
		check(scene != null and scene._host == e, "cena com a pessoa certa")
		if scene:
			for step in 3:
				scene.advance()
			scene.choose(1)
			scene.leave()
		check(e.encontros == 1 and s.bonds.state(e).stage == "dated", "uma saída")
		check(dates.complete(0).is_empty(), "não aplica duas vezes")
	else:
		check((go != null) == (choice == 1),"visibilidade no relatório")
		var leave: Button = g.hud.find_child("GoHome",true,false)
		if leave:
			leave.pressed.emit()
		check(not dates.available() and e.encontros == 0, "cancelamento sem contar encontro")
	check(g.home_screen != null and g.home_screen.visible, "retorno para casa")
	if g.home_screen:
		g.home.sleep_until_morning()
		g.home_screen.done.emit()
		ready_person(s,e)
		chat.setup(g.desk_state.pc,e.id)
		check(chat.respond("E o nosso encontro?").reply == s.bonds.state(e).date_note, "lembrança")
		check((dates.data.personal.dated in chat.personal_suggestions(personal)) == (choice == 0), "sugestões acompanham vínculo")
		chat.respond("Quer namorar comigo?")
		check(e.caso == (choice == 0), "apenas após um encontro")
		if choice == 0:
			chat.respond("Quer sair comigo?")
			check(e.caso and dates.available(), "reencontro do casal")
			chat.respond("Quero terminar")
			check(not e.caso and not dates.available(), "término cancela a saída")
		chat.close()
	g.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
