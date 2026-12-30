extends SceneTree
## As regras da edição do Combate: até quatro matérias, só sobre gente que o jogador conhece ou sobre o
## cinturão, cada uma assinada e com o motivo de estar ali; entrevista rara; nenhum parágrafo repetido
## no arquivo; ler ou escrever o site não mexe no sorteio do mundo.
##
## godot --headless -s res://tools/combate_redacao_probe.gd -- --weeks=6 [--seed=2027] [--papel=presidente]
## --fixture roda só o caso montado à mão. --legacy abre o save de empresário da 4.3.0. --full imprime tudo.
const Semana := preload("res://scripts/systems/combate_semana.gd")
const Circle := preload("res://scripts/systems/combate_circulo.gd")
const Voices := preload("res://scripts/systems/combate_vozes.gd")
const Desk := preload("res://scripts/systems/combate_redacao.gd")
const GM := preload("res://scripts/autoload/game_manager.gd")
const LEGACY := "res://tests/saves/4.3.0-empresario-26sem.json.gz"
var errors := 0
var checks := 0
var kinds := {}
var talks: Array = []
var used := {}


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		push_error("FALHA: " + message)
		errors += 1


func _old_save() -> GameWorld:
	var bytes := FileAccess.get_file_as_bytes(LEGACY).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var decoded := GM.decode(bytes)
	var raw: Dictionary = JSON.parse_string(bytes.get_string_from_utf8()) if decoded.is_empty() else decoded.data
	return GameWorld.from_dict(raw)


func _check_issue(w: GameWorld, print_all: bool) -> void:
	Combate.ensure(w)
	var archive := JSON.stringify(w.site)
	var state := w.rng.state
	var ed := Combate.latest(w)
	var all := Combate.articles(w)
	_check(Combate.editions(w).size() <= Combate.KEEP, "arquivo fora do limite")
	_check(all.slice(0, ed.a.size()) == ed.a, "a lista de matérias diverge da edição")
	_check(Combate.latest(w) == ed, "reabrir mudou a edição")
	_check(JSON.stringify(w.site) == archive, "leitura mudou o arquivo")
	_check(ed.a.size() <= Semana.MAX, "%d matérias na edição" % ed.a.size())
	_check((ed.g as Array).filter(func(n: Dictionary) -> bool: return n.k == "fato").size() <= Combate.NOTES, "notas demais")
	var circle := Circle.of(w)
	var titles := {}
	for story: Dictionary in ed.a:
		kinds[story.k] = int(kinds.get(story.k, 0)) + 1
		_check(int(story.wk) == w.week and not story.t.is_empty() and not story.l.is_empty(), "chamada incompleta")
		_check(not titles.has(story.t), "título duplicado: %s" % story.t)
		titles[story.t] = true
		_check(Voices.AUTHORS.has(story.get("by", "")), "matéria sem autor: %s" % story.t)
		_check(String(story.get("why", "")) != "", "matéria sem motivo: %s" % story.t)
		for fid: int in story.f:
			_check(w.fighter(fid) != null, "pessoa fora do elenco")
		var b := w.bout(int(story.get("bout", -1)))
		if b != null:
			_check(story.ev == w.event(b.event_id).name, "luta não corresponde à matéria")
			_check(b.status == "marcada" or (b.status == "feita" and b.week < w.week), "resultado divulgado antes do fim da semana")
		var close := (story.f as Array).any(func(id: Variant) -> bool: return circle.has(int(id)) or w.fighter(int(id)).titles_won > 0)
		_check(close or (b != null and b.title) or story.k == "ano", "matéria sobre desconhecidos: %s" % story.t)
		if story.k == "entrevista":
			_check(talks.is_empty() or w.week - int(talks.back()) >= Semana.TALK_GAP, "entrevista cedo demais")
			talks.append(w.week)
			_check(story.qa.size() == 3, "entrevista com %d perguntas" % story.qa.size())
			for item: Dictionary in story.qa:
				_check(String(item.q).ends_with("?") and not item.a.is_empty(), "pergunta ou resposta ausente")
				_check(not used.has(item.a), "resposta repetida: %s" % item.a)
				used[item.a] = w.week
		for text: String in story.p:
			if text.length() > 60:
				_check(not used.has(text), "parágrafo repetido: %s" % text)
				used[text] = w.week
		if print_all:
			print("\n", Combate.kind_name(story.k), " · ", Voices.name_of(story.by), " · ", story.why, "\n", story.t, "\n", story.l)
			for text: String in story.p:
				print(text)
			for pair: Dictionary in story.get("qa", []):
				print("P: ", pair.q, "\nR: ", pair.a)
	_check(state == w.rng.state, "a redação mexeu no sorteio do mundo")


## Um mundo mínimo: a prévia sai antes da luta, o resultado só depois de a semana fechar, e a entrevista
## usa o que foi dito no microfone.
func _fixture() -> void:
	var w := GameWorld.new()
	w.week = 4
	w.seed = 812
	w.rng.seed = 37
	for id in range(1, 10):
		var f := Fighter.new()
		f.id = id
		f.first = "Atleta"
		f.last = str(id)
		f.division = "M70"
		f.record.w = 2
		f.record.dec_w = 2
		f.sex = "f" if id > 4 else "m"
		f.retired = id == 9
		w.fighters[id] = f
	w.followed = [1]
	var event := FightEvent.new()
	event.id = 100
	event.week = 4
	event.bouts = [101]
	event.name = "Teste"
	w.events[event.id] = event
	var b := Bout.new()
	b.id = 101
	b.event_id = event.id
	b.week = event.week
	b.division = "M70"
	b.a = 1
	b.b = 2
	w.bouts[b.id] = b
	w.fighter(1).bout_id = b.id
	w.fighter(2).bout_id = b.id
	var state := w.rng.state
	var now := func() -> Array:
		w.site.erase("ent_w")
		return Semana.close(w, Circle.of(w))
	var current: Array = now.call()
	_check(current.any(func(a: Dictionary) -> bool: return a.get("bout", -1) == b.id and a.k == "previa"), "luta marcada ficou sem prévia")
	_check(not current.any(func(a: Dictionary) -> bool: return a.k == "resultado"), "resultado antes da luta")
	for a: Dictionary in current:
		_check(9 not in a.f, "aposentado entre os ativos")
	for situation: String in ["cancelada", "feita"]:
		b.status = situation
		b.result = {"method": "KO", "winner_id": 1, "round": 2, "time": 71.0}
		b.press = {"fid": 1, "tq": "Treinei esse golpe ontem."}
		var hidden: Array = now.call()
		_check(not hidden.any(func(a: Dictionary) -> bool: return a.has("bout")), "luta cancelada ou semana sem fechar publicada")
		_check(not JSON.stringify(hidden).contains(b.press.tq), "entrevista divulgada antes do fim da semana")
	w.week += 1
	w.fighter(1).history = [{"week": 4, "opp": 2, "opp_name": "Atleta 2", "res": "V", "method": "KO", "round": 2, "time": 71.0, "event": "Teste", "bout": b.id}]
	w.fighter(1).bout_id = -1
	w.fighter(2).bout_id = -1
	var after: Array = now.call()
	_check(after.any(func(a: Dictionary) -> bool: return a.get("bout", -1) == b.id and a.k == "resultado"), "resultado perdido")
	# Quem já é assunto do resultado não ganha uma segunda matéria na mesma edição: a entrevista é montada à parte.
	_check(not after.any(func(a: Dictionary) -> bool: return a.k == "entrevista"), "o mesmo atleta em duas matérias da edição")
	var talk: Dictionary = Desk.interview(w, w.fighter(1), b)
	_check(String(talk.qa[0].q).contains("Treinei esse golpe ontem"), "a entrevista não pergunta sobre o que foi dito")
	_check(state == w.rng.state, "a pauta mexeu no sorteio do mundo")
	print("caso montado: %d verificações, %d falhas" % [checks, errors])


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_fixture()
	if args.has("--fixture"):
		quit(int(errors > 0))
		return
	var weeks := 0
	var seed_v := 2027
	var gm := args.has("--papel=presidente")
	for arg in args:
		if arg.begins_with("--weeks="):
			weeks = int(arg.substr(8))
		if arg.begins_with("--seed="):
			seed_v = int(arg.substr(7))
	var w: GameWorld
	if args.has("--legacy"):
		w = _old_save()
	elif gm:
		w = Org.new_career("Liga Global de Combate", "LGC", "USA", Color.RED, Color.WHITE, Org.START_FUNDS[1], seed_v)
	else:
		w = Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, seed_v)
	w.tut["on"] = false
	for week in range(weeks + 1):
		if week > 0:
			Career.advance_week(w, false)
		_check_issue(w, args.has("--full"))
	# O JSON do jogo decodifica IDs como números reais. Normalize o tipo nos dois lados da comparação.
	_check(Combate.editions(w).size() == mini(weeks + 1, Combate.KEEP) or args.has("--legacy"), "número de edições arquivadas incorreto")
	var before: Array = JSON.parse_string(JSON.stringify(Combate.articles(w)))
	var loaded := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	_check(JSON.parse_string(JSON.stringify(Combate.articles(loaded))) == before, "matérias mudaram ao salvar e abrir")
	print("por tipo: ", kinds)
	print("Combate • %s • %d verificações • %d falhas" % [Fmt.plural(weeks + 1, "edição", "edições"), checks, errors])
	quit(int(errors > 0))
