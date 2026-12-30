extends Node
## Pontos fortes, pontos fracos e curiosidades de todo atleta (4.22), num mundo real e num fictício:
## os dois lados sempre preenchidos, sem repetir assunto nem se contradizer, nada inventado sobre
## gente de verdade e nada gravado na carreira só por abrir a ficha.
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=leitura_atleta_runner

## O que não pode sair dos dois lados ao mesmo tempo.
const CLASH := [["Queixo duro", "Queixo frágil"], ["Difícil de derrubar", "Cai fácil"], ["Convence os juízes", "Perde nas decisões"],
	["Vive grande fase", "Vive má fase"], ["Boa fase", "Vive má fase"], ["Muita rodagem", "Pouca experiência"], ["Cartel invicto", "Vive má fase"],
	["Fôlego de sobra", "Fôlego em dúvida"], ["Derruba bem", "Não derruba"], ["Mão pesada", "Falta poder de nocaute"]]
const MAX_FACT := 150

var out_dir := "user://"
var fails := 0


func _ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FALHA ") + what)
	if not cond:
		fails += 1


func _ready() -> void:
	RealWorld.pending = true
	_world(Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLUE, 20000000, 8, "Las Vegas", "", true), "mundo real")
	RealWorld.pending = false
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 500000.0, 2027)
	_world(w, "mundo fictício")
	_phases(w)
	_facts()
	print("com erro: %d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func _world(w: GameWorld, name_of: String) -> void:
	# A súmula estimada das lutas antigas nasce na primeira leitura, como na aba de estatísticas.
	for f: Fighter in w.fighters.values():
		CareerStats.ensure(f)
	var before := hash(var_to_bytes(w.to_dict()))
	var short: Array = []
	var clash: Array = []
	var twice: Array = []
	var made_up: Array = []
	var odd: Array = []
	var alone: Array = []
	var banned: Array = ["Cede sob pressão"]
	for k: String in AthleteRead.NOT_REAL:
		banned.append(String(AthleteRead.TRAITS[k][1]))
	for f: Fighter in w.fighters.values():
		var who := f.display_name()
		var read := AthleteRead.full(w, f)
		var said: Array = []
		for side: String in ["pros", "cons"]:
			if (read[side] as Array).size() < AthleteRead.MIN_SHOW:
				short.append(who)
			var keys := {}
			for it: Dictionary in read[side]:
				said.append(it.text)
				if keys.has(it.key):
					twice.append("%s: %s" % [who, it.key])
				keys[it.key] = true
				if String(it.text + it.note).contains("%") and String(it.text + it.note).contains("%s"):
					odd.append("%s: %s" % [who, it.text])
		for pair: Array in CLASH:
			if pair[0] in said and pair[1] in said:
				clash.append("%s: %s" % [who, pair])
		if RealWorld.is_real_fighter(f) or (RealWorld.is_real(w) and History.is_legend(w, f)):
			for t: String in banned:
				if t in said:
					made_up.append("%s: %s" % [who, t])
		var rival := AthleteRead.rival(w, f)
		if not rival.is_empty():
			var foe: Fighter = rival.f
			var duel := AthleteRead.versus(w, f, foe, rival.get("bout"))
			if foe.id == f.id or foe.division != f.division and rival.get("bout") == null:
				odd.append("%s contra %s" % [who, foe.display_name()])
			if duel.pros.is_empty() or duel.cons.is_empty():
				alone.append("%s contra %s" % [who, foe.display_name()])
		var facts := {}
		for it: Dictionary in Trivia.of(w, f):
			if facts.has(it.t) or String(it.t).strip_edges() == "" or String(it.t).contains("%s") or String(it.t).contains("%d"):
				odd.append("%s: %s" % [who, it.t])
			facts[it.t] = true
	_ok(short.is_empty(), "%s: todo atleta tem pontos fortes e pontos fracos %s" % [name_of, short.slice(0, 5)])
	_ok(twice.is_empty(), "%s: nenhum assunto repetido %s" % [name_of, twice.slice(0, 5)])
	_ok(clash.is_empty(), "%s: nenhum forte contradiz um fraco %s" % [name_of, clash.slice(0, 5)])
	_ok(made_up.is_empty(), "%s: nada inventado sobre gente real %s" % [name_of, made_up.slice(0, 5)])
	_ok(alone.is_empty(), "%s: contra o adversário os dois lados aparecem %s" % [name_of, alone.slice(0, 5)])
	_ok(odd.is_empty(), "%s: textos inteiros %s" % [name_of, odd.slice(0, 5)])
	if RealWorld.is_real(w):
		var known: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return not Trivia.written(w, f).is_empty())
		_ok(known.size() >= 100, "%s: fatos da vida chegam a %d atletas" % [name_of, known.size()])
	_ok(not Trivia.almanac(w).is_empty(), "%s: almanaque do elenco" % name_of)
	_ok(hash(var_to_bytes(w.to_dict())) == before, "%s: abrir a ficha não muda a carreira" % name_of)


## A fase da carreira (cartão Momento) e a leitura dizem a mesma coisa, mesmo quando os últimos
## resultados apontam para o outro lado.
func _phases(w: GameWorld) -> void:
	var bad: Array = []
	var seen := 0
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro() or f.fights() < 6:
			continue
		var kinds := Fase.KINDS.keys()
		Fase.start(w, f, String(kinds[seen % kinds.size()]), "serie")
		seen += 1
		var read := AthleteRead.full(w, f)
		var right := (read.pros if Fase.tone(f) > 0 else read.cons) as Array
		var wrong := (read.cons if Fase.tone(f) > 0 else read.pros) as Array
		# "Cartel invicto" usa a mesma chave e vale com qualquer fase: é um fato da carreira.
		if not right.any(func(it: Dictionary) -> bool: return it.key == "fase") or wrong.any(func(it: Dictionary) -> bool: return it.key == "fase" and it.area == "momento"):
			bad.append("%s: %s" % [f.display_name(), Fase.label(f)])
	_ok(seen >= 100 and bad.is_empty(), "a leitura acompanha a fase da carreira em %d atletas %s" % [seen, bad.slice(0, 5)])


## O arquivo dos fatos escritos: fonte, tamanho e nenhum repetido.
func _facts() -> void:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(Trivia.PATH))
	var all: Dictionary = raw.atletas if raw is Dictionary else {}
	_ok(all.size() >= 100, "fatos escritos de %d atletas" % all.size())
	var bad: Array = []
	for slug: String in all:
		var seen := {}
		var it: Dictionary = all[slug]
		if int(it.get("nasc", 0)) < 1950 or not String(it.get("fonte", "")).begins_with("https://") or (it.get("fatos", []) as Array).is_empty():
			bad.append(slug)
		for t: String in it.get("fatos", []):
			if t.length() > MAX_FACT or not t.ends_with(".") or seen.has(t) or t.contains("—"):
				bad.append("%s: %s" % [slug, t])
			seen[t] = true
	_ok(bad.is_empty(), "fatos com ano de nascimento, fonte e tamanho certo %s" % [bad.slice(0, 5)])
