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
	if "--mapa-estatico" in OS.get_cmdline_user_args():
		_region_test()
		print("mare_alta_test mapa %s" % ("OK" if _fail == 0 else "%d falhas" % _fail))
		get_tree().quit(0 if _fail == 0 else 1)
		return
	if "--elenco" in OS.get_cmdline_user_args():
		_cast_test()
		print("mare_alta_test elenco %s" % ("OK" if _fail == 0 else "%d falhas" % _fail))
		get_tree().quit(0 if _fail == 0 else 1)
		return
	_journal_test()
	if "--estado" in OS.get_cmdline_user_args():
		print("mare_alta_test estado %s" % ("OK" if _fail == 0 else "%d falhas" % _fail))
		get_tree().quit(0 if _fail == 0 else 1)
		return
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
	for place: String in script.journal.spec["locais"]:
		var resolved: Dictionary = script._location(place)
		_expect(resolved.has("at") and (resolved["at"] as Vector3).is_finite(), "endereço jogável ausente: " + place)
	script.journal.current = "pesca_joca"
	script._load_target()
	var pier: Dictionary = script._location("pier")
	_expect(pier.get("deck", false) and absf(script.target.y - game.piers[0].deck_y) < 0.01, "Joca não está no deque")
	game.player.global_position = script.target + Vector3.UP * 0.18
	_expect(script.begin() and script.choices.visible, "sem pesca, deveria permitir a rede em vez de concluir")
	script._close_choice()
	game.player.fishing.caught.emit({"id": "robalo", "kg": 1.4, "valor": 22})
	_expect(script.journal.flags.get("pescou_joca", false) and script.journal.evidence.has("pescado_joca"), "a captura não se conectou ao diário")
	_expect(script.begin() and game.hud.dialogue.current_id == "joaquim_vieira", "Joca não recebeu a captura")
	for i in 2:
		game.hud.dialogue.advance()
	_expect(script.journal.current == "caderno", "a partilha não desbloqueou o caderno")
	if "--viagem" in OS.get_cmdline_user_args():
		await _travel_test(game, script)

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
		_expect(diary.completed.size() == 5 and diary.current == "reflexo", "M05 não encadeou nova missão")
		_expect(diary.confirm("reflexo") and diary.confirm("bazar") and diary.confirm("duas_chaves"), "gaveta não abriu com duas chaves")
		_expect(diary.evidence.has("chave_bazar") and diary.evidence.has("folha_gaveta"), "pistas da gaveta ausentes")
		_expect(diary.confirm("encontrar_joca", 0), "Joca não propôs pesca")
		_expect(not diary.confirm("pesca_joca"), "aceitou sem captura")
		if i % 2 == 0:
			diary.flags["pescou_joca"] = true
			_expect(diary.confirm("pesca_joca"), "captura real não liberou a conversa")
		else:
			_expect(diary.fallback("pesca_joca") and diary.confirm("remendo_joca"), "alternativa da rede não avançou")
		_expect(diary.confirm("caderno") and diary.evidence.has("caderno"), "caderno não chegou ao diário")
		var before: int = diary.ledger["caixa_quiosque"]
		_expect(diary.options(diary.step()).size() == (2 if before < 420 else 3), "não aplicou limite do caixa")
		var selected := 0 if i == 0 else (1 if i == 1 else diary.options(diary.step()).size() - 1)
		_expect(diary.confirm("carga", selected), "escolha da carga não avançou")
		_expect(diary.ledger["saldo_divida"] == (117000 if i == 0 else 129000), "abate de dívida incorreto")
		_expect(diary.ledger["caixa_quiosque"] == (before - 420 if i == 1 else before), "compra não saiu do caixa")
		_expect(diary.evidence.has("enderecos_carga") == (i >= 2), "lista da carga vazou entre rotas")
		if i == 0:
			_expect(diary.confirm("solar") and diary.confirm("livia_solar", 0), "visita ao Solar não fechou")
			_expect("600 mil" in diary.evidence["oferta_solar"], "oferta no Solar incorreta")
		else:
			_expect(diary.fallback("solar") and diary.confirm("cais_livia", 1), "o caminho do cais não fechou")
			_expect("300 mil" in diary.evidence["oferta_solar"], "oferta atrasada incorreta")
		_expect(diary.completed.size() == 9 and diary.current == "delegado", "saída do Solar não levou ao delegado")
		if i == 0:
			_expect(diary.confirm("delegado"), "atendimento do delegado não avançou")
		else:
			_expect(diary.fallback("delegado") and diary.confirm("protocolo_noite"), "protocolo noturno não avançou")
		_expect(diary.evidence.has("horario_boletim") and diary.flags.get("aurelio_alertado", false) == (i != 0), "distrito perdeu o ramo escolhido")
		_expect(diary.options(diary.step()).size() == (2 if avenue else 1), "rota para Valdir ignorou a fotografia")
		_expect(diary.confirm("conselho", 0) and diary.confirm(diary.current), "anexo das câmeras não avançou")
		_expect(diary.evidence.has("video_elevador") and diary.evidence.has("livro_portaria") == avenue, "portaria misturou as provas")
		_expect(diary.confirm("taina", 0 if i == 0 else 1) and diary.confirm(diary.current), "cena dos irmãos não avançou")
		_expect(diary.confirm("quadra", i % 3) and diary.confirm(diary.current), "escolha da operação não avançou")
		_expect(diary.evidence.has("wesley_ausente") == (i >= 2), "ausência de Wesley não respeitou exposição e ajuda")
		if i == 2:
			_expect(diary.confirm("alinhar_horario", 1) and diary.confirm("corrigir_horario"), "alinhamento errado não voltou à pista")
		_expect(diary.confirm("alinhar_horario", 0) and diary.confirm("armario_clube"), "gravação não identificou o visitante")
		_expect(diary.evidence.has("gravacao_ciro"), "gravação não registrada")
		_expect(diary.confirm("destino_caderno", 4 if i == 3 else i), "escolha do caderno não avançou")
		_expect(diary.completed.size() == 15 and diary.current == "passagem", "fim do capítulo não registrado")
		_expect(diary.confirm("passagem", i % 2), "viagem não avançou")
		_expect(diary.ledger["reserva_estrada"] == (105 if i % 2 == 0 else 180), "viagem não debitou apenas a ajuda consentida")
		_expect(diary.lines(diary.step()).size() == 1 + int(i % 2 == 0) + int(i == 0), "recados não lembraram escolhas anteriores")
		_expect(diary.confirm("posto_np"), "chegada à rodoviária não registrada")
		_expect(diary.lines(diary.step()).size() == (2 if i == 3 else 1), "Marina não reagiu à publicação da folha")
		_expect(diary.confirm("marina_terminal", i % 2) and diary.completed.size() == 17, "entrevista não registrou acordo e capítulo")
		_expect(diary.options(diary.step()).size() == (3 if i % 2 == 0 else 2), "a comissão não reconheceu a ajuda da estrada")
		_expect(diary.confirm("prado_praca", 2 if i % 2 == 0 else i / 2), "entrevista da construtora não registrou acesso")
		_expect(diary.evidence.has("comissao_prado") == (i % 2 == 0) and diary.completed.size() == 18, "via de entrada da Prado não persistiu")
		_expect(diary.checkpoint(TEST_SAVE) == OK, "checkpoint não foi gravado")
		var load_back := Journal.new()
		load_back.setup()
		_expect(load_back.restore(TEST_SAVE) and load_back.ledger == diary.ledger and load_back.evidence == diary.evidence, "saldo e evidências se perderam na recarga")
	# Importa save gerado no primeiro pacote (sem ledger).
	var legacy := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	if legacy:
		legacy.store_string('{"versao":1,"etapa":"","decisoes":{"caixa":"vazio"},"evidencias":{},"elenco":["protagonista"],"concluidas":["01","02","03","04","05"]}')
		legacy.close()
		diary.setup()
		_expect(diary.restore(TEST_SAVE) and diary.current == "reflexo" and diary.ledger["caixa_quiosque"] == 240, "save v1 não retomou nem reconstituiu o caixa")
	for prop: String in ["chave", "monitor", "arquivo", "caderno", "rede", "conteiner", "registro", "gravador"]:
		var n := Campaign.Clues.create(prop)
		var model := n.get_node_or_null("Malha") as MeshInstance3D
		_expect(model != null and model.mesh.get_surface_count() == 1, "adereço ausente ou sem batching: " + prop)
		n.free()


func _cast_test() -> void:
	var ficha := {}
	var seeds := {}
	var looks := {}
	for id: String in DB.characters:
		var row: Dictionary = DB.characters[id]
		if row.has("ficha"):
			_expect(not ficha.has(int(row["ficha"])), "número de ficha repetido: " + id)
			ficha[int(row["ficha"])] = true
		var look: Dictionary = DB.cfg("jogador.aparencia", {}) if id == "protagonista" else row.get("aparencia", {})
		_expect(not look.is_empty() and str(row.get("bio", "")).length() > 48, "ficha incompleta: " + id)
		var seed := Anatomy._seed_of(look)
		_expect(not seeds.has(seed), "semente repetida: " + id)
		seeds[seed] = true
		if look.is_empty():
			continue
		_expect(DB.clothes["pecas"].has(look["blusa"]), "figurino ausente: " + id)
		var appearance := HumanBuilder.build_arrays(look)
		var face: Dictionary = appearance["face"]
		var sample: Vector4 = face.get("face_l", Vector4.ZERO)
		_expect(not looks.has(sample.x), "padrão de íris repetido: " + id)
		looks[sample.x] = true
		_expect(appearance["surfaces"].size() == 2 and sample.is_finite(), "malha inválida: " + id)
	_expect(ficha.size() == 48 and looks.size() == 49, "faltam fichas numeradas ou o taxista")
	print("%d fichas de Maré Alta + 1 voz de rua, %d perfis únicos" % [ficha.size(), looks.size()])


func _region_test() -> void:
	var data := WorldData.new()
	if not data.load_all():
		_expect(false, "metadados da Costa Verde indisponíveis")
		return
	var loc := Campaign._map_location(data, {"cidade": "Nova Paulânia", "area": "rodoviaria"})
	_expect(loc.has("at"), "terminal não encontrado em Nova Paulânia")
	if not loc.has("at"):
		return
	var point: Vector3 = loc["at"]
	_expect(point.is_finite() and not data.is_water(point.x, point.z), "ponto de desembarque inválido")
	_expect(not data.pa_rect.has_point(Vector2(point.x, point.z)), "desembarque ficou na fatia do prólogo")
	_expect(Vector2(point.x, point.z).distance_to(Vector2(10358.8, -13194.6)) < 90.0, "escolheu o terminal de outra cidade")
	_expect(Campaign._map_location(data, {"cidade": "Nova Paulânia", "area": "mosteiro"}).is_empty(), "mapa inventou um local inexistente")
	var prado := Campaign._map_location(data, {"cidade": "Nova Paulânia", "bairro": "Zona Industrial Leste", "area": "praca", "limite_bairro": 2250.0})
	var at: Vector3 = prado.get("at", Vector3.INF)
	_expect(at.is_finite() and Vector2(at.x, at.z).distance_to(Vector2(8439.2, -10725.1)) < 100.0, "não usou a praça pública do encontro provisório")



func _travel_test(game: Node, campaign: Node) -> void:
	var local: Vector3 = game.player.global_position
	campaign.journal.current = "passagem"
	campaign._load_target()
	game.player.global_position = campaign.target + Vector3.UP * 0.18
	_expect(campaign.begin(), "guichê de embarque não abriu")
	for i in 2:
		game.hud.dialogue.advance()
	_expect(campaign.choices.visible, "o ônibus não apresentou a escolha")
	var before := Clock.minutes
	campaign._resolve(0)
	_expect(campaign.journal.current == "posto_np" and Clock.minutes >= before + 76.0, "viagem não simulou o tempo")
	var arrived: Vector3 = game.player.global_position
	_expect(arrived.distance_to(campaign.target) < 2.0 and arrived.distance_to(local) > 6000.0, "jogador não chegou na região de destino")
	_expect(game.costa.cells.has(CostaVerde.cell_of(arrived)), "terminal fora das células carregadas")
	_expect(not get_tree().paused, "cidade ficou pausada na viagem")
	var saved := Journal.new()
	saved.setup()
	_expect(saved.restore(TEST_SAVE) and saved.current == "posto_np" and saved.ledger["reserva_estrada"] == 105 and absf(saved.moment - Clock.minutes) < 0.25, "checkpoint da chegada perdeu estado")
	_expect(campaign.begin(), "recados do terminal indisponíveis")
	for i in 4:
		game.hud.dialogue.advance()
	_expect(campaign.journal.current == "marina_terminal", "Marina não entrou após os recados")
	var expected: Dictionary = campaign._appearance("marina_kato")
	_expect(campaign.roles.size() == 1 and campaign.roles[0]["look"] == expected, "Marina não usa a ficha autoral")
	# Voltar fisicamente a uma região antiga não volta o capítulo nem perde o
	# destino ou a aparência ainda não montada da personagem no terminal.
	campaign._arrive(local)
	await get_tree().process_frame
	_expect(campaign.journal.current == "marina_terminal" and campaign.roles[0]["actor"] == null, "retorno ao litoral desmontou ou refez a missão")
	campaign._arrive(arrived)
	await get_tree().process_frame
	_expect(campaign.begin() and game.hud.dialogue.current_id == "marina_kato", "Marina não fala ao voltar ao terminal")
	campaign.dialogue.cancel()
	campaign._close_choice()
