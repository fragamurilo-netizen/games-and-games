extends SceneTree
## A biografia e a linha do tempo de todo mundo, num mundo fictício e no real, com lutas do jogo no meio.
## Procura molde sem preencher, luta que sumiu da história, cartel que não bate, passado inventado de
## atleta real e consulta que mexe no mundo.
## godot --headless --path . --script res://tools/biografia_test.gd [-- --real] [--save=arq.json] [--lang=en|es]
## Com --lang, também procura frase que ficou em português no mundo da loja.
var _bad := 0
var _checks := 0
var _lang := ""
const BROKEN := ["%s", "%d", "<null>", "Null", "  ", " .", " ,", ",,", "..", "()", "[]", "{", "}", " 1 vitórias", "uma vitórias", "uma derrotas", "nenhuma derrotas", "zero", "-1º", "99999"]
const LEFT := [" não ", " uma ", " foi ", " também ", " dele ", " dela ", " até ", "ação ", " lutas ", " cinturão"]
static var NAMES := RegEx.create_from_string("\\p{Lu}\\w*ação\\b|\\bdela (?=\\p{Lu})")


func check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_bad += 1
		if _bad <= 40:
			printerr("FALHOU: ", what)


func _initialize() -> void:
	var real := OS.get_cmdline_user_args().has("--real")
	var save := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--save="):
			save = a.substr(7)
		if a.begins_with("--lang="):
			_lang = a.substr(7)
	var w: GameWorld
	if save != "":
		w = GameWorld.from_dict(JSON.parse_string(FileAccess.get_file_as_string(save)))
	else:
		RealWorld.pending = real
		w = Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 500000.0, 2027)
		for i in 8:
			Career.advance_week(w, true)
	if _lang != "":
		I18n.apply(_lang)
		check(BioProse.told(), "a biografia não sai em %s" % _lang)
	var state := w.rng.state
	var t0 := Time.get_ticks_msec()
	var n := 0
	var most := 0.0
	var kinds := {}
	var parts := {"fights": 0, "moments": 0, "promise": 0, "letdowns": 0, "comebacks": 0, "rivals": 0, "legacy": 0}
	for f: Fighter in w.fighters.values():
		if not f.is_pro() and n % 5 != 0:
			continue
		n += 1
		var before := hash(f.to_dict()) if n % 40 == 0 else 0
		var t1 := Time.get_ticks_usec()
		var bio := Biography.of(w, f)
		most = maxf(most, (Time.get_ticks_usec() - t1) / 1000.0)
		kinds[bio.key] = int(kinds.get(bio.key, 0)) + 1
		_read(w, f, bio)
		for k: String in parts:
			parts[k] += int(not (bio[k] as Array).is_empty())
		if n % 3 == 0:
			_line(w, f)
		if before != 0:
			check(hash(f.to_dict()) == before, "%s mudou só de ser lido" % f.display_name())
			Biography._cache.clear()
			CareerLog._cache.clear()
			check(str(_plain(Biography.of(w, f))) == str(_plain(bio)), "%s: a história mudou na segunda leitura" % f.display_name())
	check(w.rng.state == state, "a biografia mexeu nos sorteios do mundo")
	check(n > 500, "poucos atletas lidos")
	check(kinds.size() >= 7, "faltou variedade de arcos: %s" % str(kinds))
	for k: String in parts:
		check(int(parts[k]) > 0, "nenhuma biografia tem %s" % k)
	print("%d biografias, %.1f ms em média, %.0f ms na mais cara, arcos %s, seções %s" % [n, float(Time.get_ticks_msec() - t0) / n, most, str(kinds), str(parts)])
	print("biografia_test: %d verificações, %d falhas" % [_checks, _bad])
	quit(1 if _bad > 0 else 0)


## Só os textos, para comparar duas leituras.
func _plain(v: Variant) -> Array:
	var out: Array = []
	if v is String:
		out.append(v)
	elif v is Array:
		for x: Variant in v:
			out.append_array(_plain(x))
	elif v is Dictionary:
		for k: Variant in v:
			if not String(k) in ["row", "rows"]:
				out.append_array(_plain(v[k]))
	return out


func _read(w: GameWorld, f: Fighter, bio: Dictionary) -> void:
	var who := f.display_name()
	for t: String in _plain(bio):
		# No Mundo real há história escrita só em português: a cobrança é a do mundo da loja.
		if _lang != "" and not bool(CareerLog.of(w, f).real) and not OS.get_cmdline_user_args().has("--real"):
			# Sobrenome não conta: Anunciação e "dela Cruz" são de gente.
			var bare := NAMES.sub(t, "", true)
			for b: String in LEFT:
				check(not bare.contains(b), "%s: ficou em português: %s" % [who, t.substr(0, 220)])
		for b: String in BROKEN:
			check(not t.contains(b), "%s: \"%s\" em: %s" % [who, b, t.substr(0, 220)])
	check(String(bio.title) != "" and String(bio.lead) != "", "%s sem abertura" % who)
	var log := CareerLog.of(w, f)
	var rows: Array = log.rows
	var story := ""
	var told := 0
	for c: Dictionary in bio.chapters:
		check(String(c.title) != "" and not (c.text as Array).is_empty(), "%s: capítulo vazio" % who)
		for t: String in c.text:
			check(t.length() > 8 and t[0] == t[0].to_upper(), "%s: parágrafo sem começo: %s" % [who, t.substr(0, 60)])
		if not (c.rows as Array).is_empty():
			told += (c.rows as Array).size()
			var text := " ".join(PackedStringArray(c.text))
			for r: Dictionary in c.rows:
				check(text.contains(BioProse.say(String(r.name))), "%s: a luta com %s sumiu do capítulo %s" % [who, r.name, c.title])
		story += " ".join(PackedStringArray(c.text))
	check(told == rows.size(), "%s: %d lutas nos capítulos, %d na carreira" % [who, told, rows.size()])
	if bool(log.whole) and not rows.is_empty() and int(f.record.get("nc", 0)) == 0:
		var last: Dictionary = rows.back()
		check(int(last.w1) == int(f.record.w) and int(last.l1) == int(f.record.l), "%s: cartel contado %d-%d, ficha %s" % [who, last.w1, last.l1, f.record_text()])
	if bool(log.real):
		for r: Dictionary in rows:
			check(not bool(r.h.get("past", false)) or bool(r.h.get("real", false)), "%s: luta reconstruída contada como verdade (%s)" % [who, r.name])
		if RealWorld.bio_of(f).is_empty() and History.bio(w, f).is_empty():
			for l: String in Bio.lines(w, f):
				check(not story.contains(l), "%s: vida gerada na história de atleta real: %s" % [who, l])
	for m: Dictionary in bio.promise:
		check(String(m.verdict) != "", "%s: promessa sem desfecho" % who)


func _line(w: GameWorld, f: Fighter) -> void:
	var items := CareerTimeline.items(w, f)
	var fights := items.filter(func(it: Dictionary) -> bool: return it.kind == "luta").size()
	check(fights == (CareerLog.of(w, f).rows as Array).size(), "%s: lutas na linha do tempo" % f.display_name())
	var last := -999999
	for it: Dictionary in items:
		check(int(it.week) >= last and String(it.title) != "", "%s: linha do tempo fora de ordem" % f.display_name())
		last = int(it.week)
		for b: String in BROKEN:
			check(not (String(it.title) + " " + String(it.text) + " ").contains(b) or b in ["  "], "%s: \"%s\" na linha do tempo: %s" % [f.display_name(), b, it.text])
