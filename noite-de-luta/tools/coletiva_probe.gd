extends "res://tools/season_probe.gd"
## Prova da coletiva: toda frase que o adversário pode dizer tem a pergunta que nasce dela, todo
## assunto tem as quatro respostas, e a promessa de cada uma é a que o atleta sabe cumprir. Depois
## joga N anos como empresário e N como presidente, e 40 lutas de boxe, e confere o que saiu na tela.
## godot --headless --path . --script res://tools/coletiva_probe.gd -- [--years=4] [--seed=2027] [--mostra=12]

const Ring := preload("res://scripts/systems/boxing_world.gd")
const RingTalk := preload("res://scripts/systems/boxing_press.gd")
const RingWeeks := preload("res://scripts/systems/boxing_weeks.gd")
var _bad := 0


func _fail(text: String) -> void:
	_bad += 1
	if _bad <= 40:
		print("ERRO ", text)


func _clean(text: String, where: String) -> void:
	if text.strip_edges() == "" or text.contains("%") or text.contains("{") or text.contains("|") or text.contains("[") or text.contains("—"):
		_fail("%s: \"%s\"" % [where, text])


func _book() -> void:
	var pages: Dictionary = Press._pages()
	var lines: Dictionary = pages["frases"]
	var known := {}
	for lst: Array in [Press.OPP_HOT, Press.OPP_HUMBLE, Press.OPP_COLD, Press.OPP_PLAIN, Press.OPP_STREAK, Press.OPP_AFTER_LOSS,
			Press.OPP_HOME, Press.OPP_VET, Press.OPP_YOUNG, Press.OPP_MAIN, Press.OPP_RIVAL, Press.OPP_REMATCH_LOST, Press.OPP_REMATCH_WON,
			Press.OPP_REMATCH_DRAW, Press.OPP_SHORT, Press.OPP_SLUMP, Press.OPP_CHAMP, Press.OPP_CHALLENGER]:
		for l: String in lst:
			known[l] = true
			if not lines.has(l):
				_fail("sem pergunta: %s" % l)
	var asks := {}
	for l: String in lines:
		var row: Dictionary = lines[l]
		if not known.has(l):
			_fail("pergunta para frase que ninguém diz: %s" % l)
		if asks.has(row["pergunta"]):
			_fail("pergunta repetida: %s" % row["pergunta"])
		asks[row["pergunta"]] = true
		var topic := Press._answers(String(row["tema"]))
		if Press.Vozes.name_of(String(topic.get("quem", ""))) == "":
			_fail("assunto sem repórter: %s" % row["tema"])
		for k in ["respeito", "provocar", "ko", "fin"]:
			if (topic.get(k, []) as Array).size() < 2:
				_fail("assunto sem resposta: %s %s" % [row["tema"], k])
	for key in ["extra_fim", "extra_dec", "juizes", "anuncia", "aposenta", "casa_cheia", "elogio"]:
		if ((pages["presidente"] as Dictionary).get(key, []) as Array).size() < 2:
			_fail("presidente sem pergunta: %s" % key)
	print("livro: %d frases, %d assuntos" % [lines.size(), (pages["respostas"] as Dictionary).size()])


func _initialize() -> void:
	var years := 4
	var seed_v := 2027
	var show_n := 12
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--years="):
			years = int(a.substr(8))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--mostra="):
			show_n = int(a.substr(9))
	_book()
	if years > 0:
		_manager(years, seed_v, show_n)
		_president(years, seed_v, show_n)
	_boxing(seed_v, show_n)
	print("coletiva: %s" % ("tudo certo" if _bad == 0 else "%d erros" % _bad))
	quit(1 if _bad > 0 else 0)


func _manager(years: int, seed_v: int, show_n: int) -> void:
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, seed_v)
	var keys := ["respeito", "provocar", "prometer"]
	var asks := {}
	var quotes := {}
	var n := 0
	var fits := 0
	for i in years * 52:
		_manager_turn(w, false)
		for b: Bout in Career.pending_user_bouts(w):
			if not Press.presser_open(w, b):
				continue
			var me := Press.mine(w, b)
			var page := Press._page(w, b, me)
			var ask := Press.question(w, b)
			var line := Press.opp_line(w, b)
			if page.is_empty():
				_fail("pergunta sem frase: %s" % line)
				continue
			_clean(line, "frase")
			_clean(ask, "pergunta")
			if Press.asker(w, b) == "":
				_fail("sem repórter: %s" % line)
			asks[ask] = int(asks.get(ask, 0)) + 1
			var topic := Press._answers(String(page["tema"]))
			var opts := Press.presser_options(w, b)
			for o: Dictionary in opts:
				_clean(String(o["quote"]), "resposta")
				quotes[String(o["quote"])] = true
				var k := String(o["key"])
				if k == "prometer":
					k = Press.promise_kind(me)
				if (topic[k] as Array).any(func(t: String) -> bool: return Press._say(t, me, w.fighter(b.other(me.id)).short_name()) == String(o["quote"])):
					fits += 1
			if n < show_n:
				print("\n  %s: “%s”\n  %s: %s" % [w.fighter(b.other(me.id)).short_name(), line, Press.asker(w, b), ask])
				for o: Dictionary in opts:
					print("     %-10s “%s”" % [String(o["key"]), String(o["quote"])])
			var res := Press.presser_pick(w, b, keys[n % 3])
			if String(res["text"]) == "" or String(b.press.get("ol", "")) != line:
				_fail("a frase mudou depois da resposta")
			n += 1
		Career.advance_week(w, true)
	print("\nempresário: %d coletivas, %d perguntas diferentes, %d respostas diferentes, %d%% sobre o assunto" % [n, asks.size(), quotes.size(), 100 * fits / maxi(1, n * 3)])
	if n > 0 and fits < n * 3 * 0.7:
		_fail("resposta fora do assunto demais")


func _president(years: int, seed_v: int, show_n: int) -> void:
	var w := Org.new_career("Liga Teste", "LT", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], seed_v)
	var asks := {}
	var kinds := {}
	var nights := 0
	for i in years * 52:
		_president_turn(w)
		var before := w.week
		Career.advance_week(w, true)
		for ev: FightEvent in Calendar.events_in_week(w, before):
			var opts := FightWeek.presser_options(w, ev)
			if opts.is_empty():
				continue
			nights += 1
			for o: Dictionary in opts:
				var t := FightWeek.topic(w, ev, o)
				kinds[String(o["key"])] = int(kinds.get(String(o["key"]), 0)) + 1
				if t.is_empty():
					_fail("presidente sem pergunta: %s" % o["key"])
					continue
				_clean(String(t["pergunta"]), "pergunta do presidente")
				if int(t["fighter"]) >= 0:
					_clean(String(t["diz"]), "frase do atleta")
				asks[String(t["pergunta"])] = true
				if nights <= mini(show_n, 5):
					print("  %s“%s” %s: %s  [%s]" % [w.fighter(int(t["fighter"])).short_name() + " " if int(t["fighter"]) >= 0 else "", String(t["diz"]), String(t["quem"]), String(t["pergunta"]), String(o["title"])])
			var pick: Dictionary = opts[nights % opts.size()]
			var asked := String(FightWeek.topic(w, ev, pick).get("pergunta", ""))
			FightWeek.presser_pick(w, ev, pick)
			if String((ev.report["presser"] as Array).back().get("ask", "")) != asked:
				_fail("a pergunta mudou depois da resposta")
	print("presidente: %d noites, %d perguntas diferentes, %s" % [nights, asks.size(), str(kinds)])
	if nights == 0:
		_fail("presidente sem coletiva")


func _boxing(seed_v: int, show_n: int) -> void:
	var l := Ring.new()
	l.generate(seed_v)
	l.choose(l.ladder[2][9])
	var path := "user://sonda-coletiva-%d.cpb" % Time.get_ticks_usec()
	var keys := ["respeito", "provocar", "prometer"]
	var asks := {}
	var n := 0
	var promised := 0
	var kept := 0
	var fame := [0.0, 0.0, 0.0]
	while n < 40:
		var opts := l.options()
		if opts.is_empty():
			break
		var rival := int(opts[n % opts.size()])
		var prep := {"cut": "gradual", "finish": "timing", "schedule": RingWeeks.suggested(8, "timing"), "drill": "jab", "staff": "gym", "plan": "equilibrado", "policy": "coach"}
		if not l.book(rival, "manoplas", "garantia", "normal", prep):
			_fail("boxe: contrato recusado")
			break
		if not RingTalk.open(l):
			_fail("boxe: coletiva fechada")
			break
		var said := RingTalk.talk(l)
		_clean(String(said.get("diz", "")), "boxe, frase")
		_clean(String(said.get("pergunta", "")), "boxe, pergunta")
		_clean(String(said.get("quem", "")), "boxe, repórter")
		for o: Dictionary in said.get("opts", []):
			_clean(String(o["quote"]), "boxe, resposta")
		for text: String in [said["diz"], said["pergunta"]] + (said["opts"] as Array).map(func(o: Dictionary) -> String: return o["quote"]):
			for word in ["octógono", "chão", "finaliz", "pescoço", "MMA"]:
				if text.contains(word):
					_fail("boxe fala de MMA: %s" % text)
		asks[said["pergunta"]] = true
		if n < show_n:
			print("\n  %s: “%s”\n  %s: %s" % [l.w.fighter(rival).last, said["diz"], said["quem"], said["pergunta"]])
			for o: Dictionary in said["opts"]:
				print("     %-10s “%s”" % [String(o["key"]), String(o["quote"])])
		var me := l.w.fighter(l.player)
		var before: Dictionary = l.pending.red.duplicate(true)
		var fame0 := me.popularity
		var key: String = keys[n % 3]
		var res := RingTalk.pick(l, key)
		_clean(String(res.get("r", "")), "boxe, manchete")
		if not RingTalk.pick(l, key).is_empty() or l.pending.red.attrs == before.attrs:
			_fail("boxe: resposta repetida ou sem efeito")
		fame[n % 3] += me.popularity - fame0
		if not l.save(path) or not l.restore(path, false) or l.pending.press != res:
			_fail("boxe: a coletiva se perdeu no arquivo")
			break
		var orders: Array = []
		var outcome := l.simulate([], orders)
		var row := l.finish(outcome, orders)
		if key == "prometer":
			promised += 1
			kept += int(bool(row.press.kept))
			if bool(row.press.kept) != (outcome.winner == 0 and outcome.method in ["KO", "TKO"]):
				_fail("boxe: promessa cobrada errado")
		var engine: Variant = l.open_match(row)
		engine.replay(row.plans)
		if engine.result != row.result:
			_fail("boxe: a reprise não bate com a luta")
		n += 1
	print("boxe: %d coletivas, %d perguntas diferentes, promessas cumpridas %d de %d, fama somada %s" % [n, asks.size(), kept, promised, str(fame)])
	if n < 20:
		_fail("boxe: carreira curta demais")
