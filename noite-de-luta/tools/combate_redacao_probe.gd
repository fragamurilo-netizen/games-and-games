extends SceneTree
## godot --headless -s res://tools/combate_redacao_probe.gd -- --weeks=6
## --legacy abre o save de empresário da 4.3.0. --full imprime cada edição.
const Desk := preload("res://scripts/systems/combate_redacao.gd")
const GM := preload("res://scripts/autoload/game_manager.gd")
const LEGACY := "res://tests/saves/4.3.0-empresario-26sem.json.gz"
var errors := 0
var checks := 0
var kinds := {}


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		push_error(message)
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
	var t := Time.get_ticks_usec()
	var ed := Combate.latest(w)
	var read := Time.get_ticks_usec() - t
	var all := Combate.articles(w)
	_check(Combate.editions(w).size() <= Combate.KEEP, "Arquivo fora do limite")
	_check(all.slice(0, ed.a.size()) == ed.a, "A lista de matérias diverge da edição")
	_check(Combate.latest(w) == ed, "Reabrir mudou a edição")
	_check(JSON.stringify(w.site) == archive, "Leitura mudou o arquivo")
	_check(ed.a.size() >= 6, "Edição sem pautas suficientes")
	var subjects := []
	var titles := {}
	print("\nEdição %d • %d matérias • leitura %d µs • arquivo completo %d bytes" % [w.week, ed.a.size(), read, archive.to_utf8_buffer().size()])
	for story: Dictionary in ed.a:
		kinds[story.k] = int(kinds.get(story.k, 0)) + 1
		_check(int(story.wk) == w.week and not story.t.is_empty() and not story.l.is_empty(), "Chamada incompleta")
		_check(not titles.has(story.t), "Título duplicado")
		titles[story.t] = true
		if story.k not in ["entrevista", "duelo", "radar", "bastidor", "raiox"]:
			continue
		for fid: int in story.f:
			_check(w.fighter(fid) != null, "Pessoa fora do elenco")
		if story.has("bout"):
			var b := w.bout(int(story.bout))
			_check(b != null and b.has(int(story.f[0])) and b.has(int(story.f[1])) and story.ev == w.event(b.event_id).name, "Luta não corresponde à matéria")
			_check(b.status == "marcada" or (b.status == "feita" and b.week < w.week), "Resultado divulgado antes do fim da semana")
		if story.k == "entrevista":
			_check(not subjects.has(story.f[0]), "Convidado repetido")
			subjects.append(story.f[0])
			_check(story.qa.size() >= 5, "Entrevista curta")
			for item: Dictionary in story.qa:
				_check(String(item.q).ends_with("?") and not item.a.is_empty(), "Pergunta ou resposta ausente")
		print("\n", Combate.kind_name(story.k), "  /  ", story.t)
		if print_all:
			print(story.l)
			for paragraph: String in story.p:
				print(paragraph)
			for pair: Dictionary in story.get("qa", []):
				print("Combate — ", pair.q, "\n", w.fighter(int(story.f[0])).short_name(), " — ", pair.a)
	_check(subjects.size() >= 2, "Falta a segunda entrevista")
	var start := Time.get_ticks_usec()
	var supplement := Desk.supplement(w, [])
	print("Pauta avulsa • %d matérias em %d µs" % [supplement.size(), Time.get_ticks_usec() - start])
	_check(supplement == Desk.supplement(w, []), "Sorteio da pauta instável")
	_check(state == w.rng.state, "A redação alterou o RNG")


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
		f.record.w = 2
		f.record.dec_w = 2
		f.sex = "f" if id > 4 else "m"
		f.retired = id == 9
		w.fighters[id] = f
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
	b.a = 1
	b.b = 2
	w.bouts[b.id] = b
	w.event_counters["_real"] = 1
	var state := w.rng.state
	var original := JSON.stringify(w.to_dict(false))
	var current := Desk.supplement(w, [])
	_check(JSON.stringify(w.to_dict(false)) == original, "A pauta mudou o mundo")
	_check(current.any(func(a: Dictionary) -> bool: return a.get("bout", -1) == b.id), "Agenda de luta confirmada ausente")
	for a: Dictionary in current:
		_check(9 not in a.f, "Atleta aposentado entrou na seleção de ativos")
		if a.k == "entrevista":
			_check(a.p[0].contains("fictícia"), "Fala fictícia apresentada como real")
	for situation: String in ["cancelada", "feita"]:
		b.status = situation
		b.result = {"method": "KO", "winner_id": 1}
		b.press = {"fid": 1, "tq": "Treinei esse golpe ontem."}
		var hidden := Desk.supplement(w, [])
		_check(not hidden.any(func(a: Dictionary) -> bool: return a.has("bout")), "Luta cancelada ou semana sem fechar publicada")
		_check(not JSON.stringify(hidden).contains(b.press.tq), "Entrevista divulgada antes do fechamento")
	w.week += 1
	var after := Desk.supplement(w, [])
	_check(after.any(func(a: Dictionary) -> bool: return a.get("bout", -1) == b.id and a.k == "entrevista" and a.qa[0].a == b.press.tq), "Depoimento da luta perdido")
	_check(not after.any(func(a: Dictionary) -> bool: return a.k == "raiox"), "Análise sem estatísticas")
	_check(state == w.rng.state, "A pauta da simulação alterou o RNG")
	print("Teste controlado • privacidade, aviso de ficção, cancelamento, semana aberta e declaração após a luta • %d verificações • %d falhas" % [checks, errors])


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_fixture()
	if args.has("--fixture"):
		quit(int(errors > 0))
		return
	var weeks := 0
	var seed_v := 2027
	for arg in args:
		if arg.begins_with("--weeks="):
			weeks = int(arg.substr(8))
		if arg.begins_with("--seed="):
			seed_v = int(arg.substr(7))
	var w := _old_save() if args.has("--legacy") else Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, seed_v)
	w.tut["on"] = false
	for week in range(weeks + 1):
		if week > 0:
			Career.advance_week(w, false)
		_check_issue(w, week == 0 or args.has("--full"))
	# O JSON do jogo decodifica IDs como números reais. Normalize o tipo
	# nos dois lados da comparação sem alterar textos ou valores.
	_check(Combate.editions(w).size() == mini(weeks + 1, Combate.KEEP) or args.has("--legacy"), "Número de edições arquivadas incorreto")
	var before: Array = JSON.parse_string(JSON.stringify(Combate.articles(w)))
	var loaded := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	_check(JSON.parse_string(JSON.stringify(Combate.articles(loaded))) == before, "Matérias mudaram ao salvar e abrir")
	print("\nPautas por seção • ", kinds)
	print("Combate • %s • %d verificações • %d falhas" % [Fmt.plural(weeks + 1, "edição", "edições"), checks, errors])
	quit(int(errors > 0))
