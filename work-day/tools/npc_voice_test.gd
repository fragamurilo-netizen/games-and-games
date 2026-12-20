extends Node
## Exercita o texto final, inclusive quando o perfil não possui os campos
## requisitados. Os tiques são provocados com os próprios perfis antigos.
var checks := 0
var failed := 0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 3080
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		var sim := OfficeSim.new()
		sim.setup(cid, "f", 777)
		var e := sim.staff[0]
		var other := sim.staff[1]
		_structured(e)
		_repeats(e, other)
		_missing(e)
		_catalog(e)
		_break_lines(sim)
		print(cid, " · voz · ", checks, " verificações · ", failed, " falhas")
	get_tree().quit(1 if failed else 0)


func _check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		if failed <= 10:
			push_error(why)


func _structured(e: Employee) -> void:
	var exact := "Sim. Eu te procuro amanhã às 10h15, então."
	for tic: String in ["nem", "sabe?", "né", "literalmente", "olha", "pior que"]:
		e.mente.voz = {"tiques":[tic], "prolixo":1.0}
		for i in 64:
			var text := NpcVoice.finish(exact, e, "casual", {}, rng, true, true)
			_check(text == exact, text)
			var line := NpcVoice.realize("flerte_corta", e, "casual", {}, rng)
			_check(line == e.g(e.mente.voice_last.flerte_corta), line)
			var casual := NpcVoice.realize("supervisionado_ok", e, "casual", {}, rng)
			_check(not casual.begins_with("Nem, ") and "?." not in casual and "Literalmente," not in casual, casual)
	var x := NpcVoice.finish("[O senhor|A senhora] sabe se {eu} já chegou?", e, "formal", {"eu":e.apelido}, rng, true)
	_check(x == "A senhora sabe se " + e.apelido + " já chegou?", x)


func _repeats(e: Employee, other: Employee) -> void:
	var prev := ""
	for i in 100:
		var a := NpcVoice.realize("cumprimentar_seco", e, "formal", {}, rng)
		_check(a != prev, "repetição por grupo " + a)
		NpcVoice.realize("cumprimentar_seco", other, "formal", {}, rng)
		NpcVoice.realize("supervisionado_ok", e, "casual", {}, rng)
		_check(e.mente.voice_last.cumprimentar_seco == a, "memória independente por pessoa e grupo")
		prev = a


func _missing(e: Employee) -> void:
	for missing: Dictionary in [{}, {"filhos":""}, {"filhos":"   "}, {"filhos":null}]:
		_check(NpcVoice.realize("vida_filhos", e, "casual", missing, rng) == "", "não inventar família")
	_check(NpcVoice.finish("Falo com {o_amigo} sobre isso.", e, "casual", {}, rng) == "", "não apagar só o nome")
	_check(NpcVoice.finish("Vou fazer #ausente#.", e, "casual", {}, rng) == "", "não vazar uma chave")
	for i in 50:
		var sub := NpcVoice.finish("Estou revendo #trabalho_coisa#.", e, "casual", {}, rng)
		_check(sub in ["Estou revendo aquele relatório.", "Estou revendo a apresentação."], sub)
	var entry := {"formal":["Oi, {amigo}."], "grosso":["Agora não."], "casual":["Bom dia."]}
	_check(NpcVoice._select(entry, "formal", rng, {}, "") == "Bom dia.", "alternativa neutra")
	var task := "Pasta #5, {eu} e [A|B]"
	var result := NpcVoice.finish("Entreguei {tarefa}.", e, "casual", {"tarefa":task, "eu":e.apelido}, rng)
	_check(result == "Entreguei " + task + ".", "texto interpolado uma única vez")


func _catalog(e: Employee) -> void:
	var fields: Dictionary = {}
	var data := NpcVoice.data()
	for match_field: RegExMatch in NpcVoice._field_rx().search_all(JSON.stringify(data)):
		fields[match_field.get_string(1)] = "teste"
	for id: String in data:
		if id.begins_with("_"):
			continue
		for reg: String in ["formal", "casual", "grosso"]:
			var pool: Array = data[id].get(reg, []) if data[id] is Dictionary else data[id]
			for line: String in pool:
				var result := NpcVoice.finish(line, e, reg, fields, rng, true)
				_check(result != "" and "{" not in result and "#" not in result and "(a)" not in result and "?." not in result and "!." not in result, id + " " + result)


func _break_lines(sim: OfficeSim) -> void:
	var breaks := sim.breaks
	var d := breaks.data
	for kind: String in d.items:
		for tone: String in d.tones:
			for profile: String in d.profiles:
				for repeat in [0, 4]:
					var result := breaks.reaction(kind, tone, "K", "lunch", profile, repeat)
					breaks._spoken(result, kind, tone, profile)
					var previous: String = result.line
					breaks._spoken(result, kind, tone, profile)
					_check(previous != result.line and not result.line.is_empty() and not result.context.is_empty(), "variação na pausa " + kind + "/" + tone)
