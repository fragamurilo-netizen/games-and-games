extends Node
## Save, celular, as 57 missões e o catálogo de minijogos, sem abrir a cidade.
##   godot --headless --path . -- --tool=story_test

var _fails: Array[String] = []


func _ready() -> void:
	_missions()
	_games()
	_phone()
	_save()
	if _fails.is_empty():
		print("história: tudo certo")
	else:
		for f in _fails:
			print("FALHA: ", f)
		print("%d FALHAS" % _fails.size())
	get_tree().quit(0 if _fails.is_empty() else 1)


func _fail(msg: String) -> void:
	_fails.append(msg)


func _missions() -> void:
	var rows: Array = DB.story.get("missoes", [])
	if rows.size() != 57:
		_fail("eram 57 missões, vieram %d" % rows.size())
	var seen := {}
	var choices := 0
	for row in rows:
		var id := int(row["id"])
		if seen.has(id):
			_fail("missão repetida %d" % id)
		seen[id] = true
		if row.get("escolha", false):
			choices += 1
			if (row.get("opcoes", []) as Array).size() < 3:
				_fail("missão %d sem opções de escolha" % id)
	for i in range(1, 58):
		if not seen.has(i):
			_fail("falta a missão %d" % i)
	if choices != 5:
		_fail("eram 5 escolhas, vieram %d" % choices)
	var graph_problems := DialogueGraph.problems(DialogueGraph.build())
	if graph_problems.size() > 0:
		_fail("grafo de fala: %s" % graph_problems[0])
	if Intent.wait_for_car(false, 12.0, 1.0):
		_fail("o pedestre entra na espera cedo demais")
	if not Intent.wait_for_car(true, 12.0, 1.0):
		_fail("o pedestre larga a espera na borda")
	if not RegionTraffic.wants_bypass(true, 2.0, 40.0, false, 30.0, 0.0, 5.0, false):
		_fail("o contorno não sai com a contramão livre")
	if RegionTraffic.wants_bypass(true, 2.0, 40.0, false, 20.0, -10.0, 5.0, false):
		_fail("o contorno sai com carro vindo na contramão")
	var board := Missions.new()
	add_child(board)
	board.setup(null)
	if board.current_id != 1 or board.stage != "ir":
		_fail("a campanha não começa na missão 1")
	board.stage = "falar"
	if board.talk() == "":
		_fail("falar não conclui a missão")
	if not 1 in board.done or board.current_id != 2:
		_fail("concluir a 1 não abre a 2")
	board.start(15)
	board.stage = "escolha"
	if not board.choose("ninguem"):
		_fail("a escolha do caderno não registra")
	if String(board.choices.get(15, "")) != "ninguem":
		_fail("a escolha não ficou gravada")


func _games() -> void:
	var rows: Array = DB.minigames.get("jogos", [])
	if rows.size() < 120:
		_fail("o cap. 15 pede ~120 minijogos, há %d" % rows.size())
	var desk := Minigames.new()
	add_child(desk)
	desk.setup(null)
	Game.money = 500
	var before := Game.money
	var result: Dictionary = desk.play("sinuca", 1.0)
	if not result.get("ok", false) or int(result.get("pontos", 0)) < 55:
		_fail("sinuca perfeita não pontua: %s" % result)
	if Game.money <= before:
		_fail("sinuca ganha não paga")
	var miss: Dictionary = desk.play("nao_existe", 1.0)
	if miss.get("ok", true):
		_fail("minijogo inexistente passou")


func _phone() -> void:
	if Phone.APPS.size() != 22:
		_fail("o celular tem %d apps, o cap. 31 lista 22" % Phone.APPS.size())
	var phone := Phone.new()
	add_child(phone)
	phone.setup(null)
	var bank := phone.text_for("banco")
	if not bank.contains("R$"):
		_fail("o banco não mostra o saldo")
	if phone.text_for("telefone") == "":
		_fail("o telefone abre vazio")


func _save() -> void:
	Clock.minutes = 8800.0
	Game.money = 4321
	Game.wanted = 2
	var board := Missions.new()
	add_child(board)
	board.setup(null)
	board.stage = "falar"
	board.talk()
	var data := {
		"versao": SaveGame.VERSION,
		"relogio": Clock.minutes,
		"dinheiro": Game.money,
		"estrelas": Game.wanted,
		"jogador": {},
		"missoes": board.snapshot(),
		"celular": {"notas": "página cifrada", "bateria": 0.5, "silencio": true, "fotos": [], "mensagens": []},
		"minijogos": {"sinuca": 0.2},
		"mundo": {"mortos": [], "feridos": []},
	}
	if not SaveGame.write_data(data):
		_fail("não gravou o save")
		return
	var back := SaveGame.read()
	if int(back.get("dinheiro", 0)) != 4321 or int(back.get("missoes", {}).get("atual", 0)) != 2:
		_fail("o save não voltou igual: %s" % back)
	Clock.minutes = 10.0
	Game.money = 1
	Game.wanted = 0
	var host := Node.new()
	add_child(host)
	SaveGame.apply(host, back)
	if absf(Clock.minutes - 8800.0) > 0.1 or Game.money != 4321 or Game.wanted != 2:
		_fail("carregar não devolve relógio, dinheiro e estrelas")
