extends Node
## Exercita as seis escalas na partida com a planta real de cada unidade.
## A ferramenta posiciona o jogador nos destinos para testar o atendimento pelo E.

var g
var work
var player: Player
var checks := 0
var failures := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _check(valid: bool, what: String) -> bool:
	checks += 1
	if not valid:
		failures += 1
		push_error(what)
	return valid


func _press() -> void:
	var ev := InputEventAction.new()
	ev.action = "interagir"
	ev.pressed = true
	player._unhandled_input(ev)


func _run() -> void:
	g = load("res://scripts/game_root.gd").new()
	g.set_meta("opcoes_inicio", {"vida_livre": true, "perfil": {"nome": "Renata"}})
	add_child(g)
	if not g.built:
		await g.ready_to_play
	work = g.careers
	player = g.player
	var spawn := player.global_position
	Clock.paused = true
	g.interiors.wait_all()
	for city: Dictionary in g.costa.data.meta.cidades:
		if city.get("vila", false):
			continue
		var center := Vector3(city.c[0], 0, city.c[1])
		var desk: Dictionary = work._nearest(["redacao"], center)
		_check(not desk.is_empty() and city.nome in desk.nome, "Redação em " + city.nome)
	for id: String in work.jobs:
		player.global_position = spawn
		Clock.minutes = 9 * 60
		_turn(id)
		g.phone.hide_phone()
		if not work.shift.is_empty():
			work._leave(false)
	_check(not work.news.is_empty() and work.news[0] in g.phone.text_for("noticias"), "Matéria publicada")
	Clock.minutes = 1440 + 540
	work.index = work.jobs.keys().find("mercado")
	work.begin()
	work.text_for()
	work.perform("aceitar")
	if _check(not work.shift.is_empty(), "Nova escala no dia seguinte"):
		work.perform("desistir")
		work.perform("voltar")
		_check(not work.shift.is_empty(), "Voltar na confirmação")
		Clock.advance(1441)
		work._process(1.0)
		_check(work.shift.is_empty() and work.record.mercado.faltas == 1, "Reserva vencida")
	# Dá tempo ao motor de retirar os nós das seis plantas e dos uniformes.
	player.global_position = spawn
	await get_tree().process_frame
	await get_tree().process_frame
	print("Carreiras · %d verificações · %d falhas" % [checks, failures])
	get_tree().quit(1 if failures else 0)


func _turn(id: String) -> void:
	work.index = work.jobs.keys().find(id)
	work.begin()
	work.text_for()
	if not _check(not work._station.is_empty(), "Unidade de " + id):
		return
	if not work.jobs[id].get("livre", false):
		work.perform("aceitar")
		_check(work.shift.is_empty(), "Exigir formação em " + id)
		g.college.diplomas[id] = {"nota": 9, "data": Clock.date_label(), "campus": "Centro"}
	work.perform("aceitar")
	if not _check(not work.shift.is_empty(), "Escala de " + id):
		return
	var station: Dictionary = work.shift.base
	_check(work.prompt() == "" and g.hud.waypoint.is_equal_approx(DB.v3(station.porta)), "GPS e presença em " + id)
	work.interact()
	_check(work.shift.etapa == -1, "Ponto remoto bloqueado")
	var bd: Dictionary = g.costa.data.building(int(station.lote))
	var b: Building = g.interiors.build_now(bd)
	# vaga de escritório: o ponto é no andar da empresa (o jogador sobe pelo elevador)
	player.global_position = b.entrance_inside + Vector3.UP * Plan.FLOOR_H * float(station.get("andar", 0))
	print("Escala ", id, " · ", station.nome, " · ", b.entrance_inside)
	var before := player.looks.duplicate(true)
	var money := Game.money
	if not _check("Bater ponto" in work.prompt(), "Térreo de " + id):
		return
	_press()
	if not _check(work.shift.etapa == 0 and player.looks != before, "Bater ponto e vestir uniforme de " + id):
		return
	var steps: int = work._tasks[id].tarefas.size()
	var base := int(work.shift.valor)
	for i in steps:
		var dest: Dictionary = work._place()
		player.global_position = b.entrance_inside + Vector3.UP * Plan.FLOOR_H * float(station.get("andar", 0))
		if dest != work.shift.base:
			_check(work.prompt().is_empty(), "Sair da unidade para tarefa externa")
			player.global_position = DB.v3(dest.porta)
		if not _check(work.prompt() != "", "Endereço de %s, etapa %d" % [id, i]):
			return
		if i == 1:
			var snap: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(g)))
			SaveGame.apply(g, snap)
			_check(work.shift.etapa == 1 and not work._deciding, "Retomar turno em " + id)
		_press()
		if not _check(g.phone.open_app == "carreira" and work.options().size() == 3, "Escolhas em " + id):
			return
		var options: Array = work.options()
		var correct := -1
		for j in options.size():
			if options[j][0] == "resposta_0":
				correct = j
		_check(correct >= 0 and "{" not in g.phone._body.text, "Dados do atendimento em " + id)
		g.phone._choices.get_child(correct).pressed.emit()
		g.phone.hide_phone()
		if i + 1 < steps:
			_check(Game.money == money and work.shift.etapa == i + 1, "Ainda sem pagamento")
	_check(work.shift.is_empty() and Game.money == money + roundi(base * 1.2), "Pagamento único de " + id)
	_check(work.record.has(id) and work.record[id].acertos == steps, "Histórico de " + id)
	_check(player.looks.blusa == before.blusa and player.looks.calca == before.calca, "Roupa devolvida em " + id)
	work.text_for()
	work.perform("aceitar")
	_check(work.shift.is_empty(), "Segundo turno bloqueado em " + id)
	g.interiors._drop(int(station.lote))
