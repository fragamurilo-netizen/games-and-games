extends Node
## godot --headless --path . -- --tool=mare_alta_test
## Valida a campanha pelo Main real, entre cenas no mundo e a leitura do save.

const Journal = preload("res://scripts/story/journal.gd")
const Campaign = preload("res://scripts/story/campaign.gd")
const TEST_SAVE := "user://test/mare-alta.json"

var _fail := 0


func _ready() -> void:
	_run.call_deferred()


func _expect(condition: bool, label: String) -> void:
	if condition:
		return
	_fail += 1
	push_error("Maré Alta: " + label)


func _run() -> void:
	_journal_test()
	# Entrada de produção sem escrever o save de produção. Conecta o módulo
	# no mesmo evento da LoadingScreen que o botão Novo jogo.
	var main: Node = get_parent()
	main.start_game()
	var game := await _find_game(main)
	if not game:
		_expect(false, "cidade não ficou pronta")
		get_tree().quit(1)
		return
	var script := Campaign.new()
	script.checkpoint_path = TEST_SAVE
	game.add_child(script)
	script.setup(game, false)
	_expect(game.player.global_position.distance_to(script.target) < 1.0, "começa no ponto da história")
	_expect(script.begin(), "taxista não é interagível")
	await get_tree().process_frame
	_expect(game.hud.dialogue.current_id == "motorista_mare_alta", "fala não chegou à caixa real")
	_expect(game.hud.dialogue.story_portrait.visible and not game.hud.dialogue.used_fallback, "retrato personalizado ausente")
	_expect(script._appearance("motorista_mare_alta") == script.roles[0]["look"], "ator e retrato usam rostos distintos")
	for i in 2:
		game.hud.dialogue.advance()
	_expect(script.choices.visible, "escolhas não abriram")
	script._resolve(1)
	_expect(script.journal.current == "toldo" and not get_tree().paused, "decisão da rota não foi aplicada")
	_expect(not script.begin(), "interação permitida longe do objetivo")
	_expect(script.target.is_finite() and script._location("sala").has("unit"), "faltam alvos reais")
	# O solver precisa conduzir da rua ao prédio e até a sala da cena.
	var room := script._location("sala")
	var inside: Vector3 = room.get("at", Vector3.INF)
	var door: Vector3 = room.get("outside", Vector3.INF)
	var path: PackedVector3Array = game.nav.path(door, -1, 0, inside, int(room.get("bid", -1)), 0)
	_expect(path.size() >= 2, "sala sem caminho a partir da portaria")
	var resumed := Journal.new()
	resumed.setup()
	_expect(resumed.restore(TEST_SAVE) and resumed.current == "toldo", "checkpoint não retomou a rota")
	script._toggle_journal()
	_expect(script.card.visible, "diário não abriu")
	script._show_bio("motorista_mare_alta")
	_expect(script.content.get_child_count() == 5, "ficha e retrato não abriram")
	script._hide_journal()
	_expect(not get_tree().paused, "diário deixou a cidade pausada")
	print("mare_alta_test %s" % ("OK" if _fail == 0 else "%d falhas" % _fail))
	get_tree().quit(0 if _fail == 0 else 1)


func _find_game(main: Node) -> Node:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 120_000:
		var world := main.get_node_or_null("Jogo")
		if world and world.built:
			return world
		await get_tree().process_frame
	return null


func _journal_test() -> void:
	var diary := Journal.new()
	diary.setup()
	var catalog: Dictionary = diary.spec["etapas"]
	for id: String in catalog:
		var beat: Dictionary = catalog[id]
		for line: Array in beat["falas"]:
			_expect(DB.characters.has(line[0]), "%s: personagem desconhecido" % id)
		for person: String in beat.get("elenco", []) + beat.get("descobrir", []):
			_expect(not DB.characters.get(person, {}).get("aparencia", {}).is_empty(), "%s sem modelo" % person)
	var alternatives := ["emprestimo", "carro_otavio", "enterro_pago", "discussao"]
	for i in 4:
		diary.setup()
		_expect(not diary.confirm("toldo"), "aceitou etapa de outra rota")
		_expect(diary.confirm("rodoviaria", i % 2), "rota não abriu")
		var avenue := i % 2 == 0
		_expect(diary.confirm("avenida" if avenue else "toldo"), "rota não fechou")
		_expect(diary.evidence.has("toldo") != avenue, "rota não afetou evidência")
		_expect(diary.confirm("ro", i % 3) and diary.confirm("valdir") and diary.confirm("sala", i % 2), "apartamento não fechou")
		_expect(diary.evidence.has("foto") == avenue and diary.evidence.has("cartao_remo") != avenue, "pistas da sala não são exclusivas")
		_expect(diary.confirm("velorio", i), "escolha do velório falhou")
		_expect(diary.confirm(diary.current), "conversa de saída não avançou")
		for clue: String in alternatives:
			_expect(diary.evidence.has(clue) == (alternatives[i] == clue), "misturou pistas exclusivas do velório")
		_expect(diary.confirm("quiosque", i % 2) and diary.confirm("fechar_caixa", i % 3), "turno não fechou")
		_expect(diary.options(diary.step()).size() == (3 if avenue else 2), "contestar dívida ignora confiança de Dalva")
		_expect(diary.confirm("divida", 2 if avenue else 1), "dívida não fechou")
		_expect(diary.completed.size() == 5 and diary.current == "", "fim do trecho não registrado")
		_expect(diary.checkpoint(TEST_SAVE) == OK, "checkpoint não foi gravado")
