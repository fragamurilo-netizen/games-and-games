extends SceneTree
## Teste rápido das rivalidades (1.68): capítulos, arquivo com a história, botar lenha e baixar o
## tom (com o intervalo entre movimentos), o vídeo do presidente, o puxão no casamento de lutas, a
## rivalidade entrando no motor da luta e a volta pelo save.
## godot --headless --path . --script res://tools/rivalry_test.gd

var fails := 0


func _ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FALHA ") + what)
	if not cond:
		fails += 1


## Dois ranqueados da mesma categoria (a carreira nova começa sem atletas na casa).
func _pair(w: GameWorld) -> Array:
	for div: String in w.rankings:
		var lst: Array = w.rankings[div]
		if lst.size() >= 4:
			return [w.fighter(int(lst[2])), w.fighter(int(lst[3]))]
	return []


func _initialize() -> void:
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var p := _pair(w)
	_ok(p.size() == 2, "dois ranqueados da mesma categoria")
	var a: Fighter = p[0]
	var b: Fighter = p[1]
	# Capítulos.
	Rivalry.add(w, a, b, 20.0, "provocação pública")
	_ok(Rivalry.heat(w, a, b) >= 19.0, "a rivalidade nasce (%.1f)" % Rivalry.heat(w, a, b))
	Rivalry.add(w, a, b, 5.0, "provocação pública")
	_ok(Rivalry.chapters(w, a, b).size() == 1, "o mesmo assunto na mesma quinzena não repete capítulo")
	w.week += 3
	Rivalry.add(w, a, b, 6.0, "briga no hotel", "", "Briga no hotel da pesagem")
	var chs := Rivalry.chapters(w, a, b)
	_ok(chs.size() == 2 and String(chs[0][1]) == "Briga no hotel da pesagem", "capítulo novo, o mais recente primeiro")
	for i in 12:
		w.week += 3
		Rivalry.add(w, a, b, 1.0, "assunto %d" % i)
	_ok(Rivalry.chapters(w, a, b).size() == Rivalry.LOG_MAX, "guarda só os %d mais recentes" % Rivalry.LOG_MAX)
	# Puxão no casamento de lutas.
	_ok(Rivalry.pull(w, a, b) >= Rivalry.heat(w, a, b) * 0.2 - 0.01, "rivalidade com nome puxa a luta (%.1f posições)" % Rivalry.pull(w, a, b))
	# Botar lenha e o intervalo.
	_ok(Rivalry.act_wait(w, a, b) == 0, "pode mexer na rivalidade")
	var h0 := Rivalry.heat(w, a, b)
	var fame0 := a.popularity
	Rivalry.stoke(w, a, b)
	_ok(Rivalry.heat(w, a, b) > h0, "botar lenha esquenta (%.1f para %.1f)" % [h0, Rivalry.heat(w, a, b)])
	_ok(a.popularity >= fame0, "e dá fama")
	_ok(Rivalry.act_wait(w, a, b) == Rivalry.ACT_WEEKS, "depois espera %d semanas" % Rivalry.ACT_WEEKS)
	_ok(String(Rivalry.chapters(w, a, b)[0][1]).contains("botou lenha") or String(Rivalry.chapters(w, a, b)[1][1]).contains("botou lenha"), "a provocação vira capítulo")
	# A rivalidade entra na luta pela pesagem.
	var bt := Bout.new()
	bt.id = 999999
	bt.a = a.id
	bt.b = b.id
	bt.division = a.division
	bt.rounds = 3
	bt.event_id = -1
	var wi := Career.weigh_in(w, bt)
	_ok(float(wi.get("grudge", 0.0)) > 0.3, "a pesagem leva o calor da rivalidade (%.2f)" % float(wi.get("grudge", 0.0)))
	var e := Career.engine_for(w, bt, true)
	var calm := Persona.profile(a)
	_ok(float(e.pers[0]["composure"]) < float(calm["composure"]), "no motor, menos sangue-frio (%.2f para %.2f)" % [float(calm["composure"]), float(e.pers[0]["composure"])])
	_ok(float(e.pers[0]["boldness"]) > float(calm["boldness"]) or float(calm["boldness"]) >= 1.0, "e mais ousadia")
	var said := false
	e.begin_round()
	for ev: Dictionary in e.events:
		if String(ev.get("text", "")).contains("luvas") or String(ev.get("text", "")).contains("cumprimento"):
			said = true
	_ok(said, "sem toque de luvas no primeiro round")
	# Baixar o tom até a paz: vai para o arquivo com a história.
	w.week += Rivalry.ACT_WEEKS
	for i in 12:
		if Rivalry.entry(w, a.id, b.id).is_empty():
			break
		Rivalry.cool(w, a, b)
		w.week += Rivalry.ACT_WEEKS
	_ok(Rivalry.entry(w, a.id, b.id).is_empty(), "baixar o tom esfria até acabar")
	var old := Rivalry.archived(a, b.id)
	_ok(String(old.get("end", "")) == "paz" and not (old.get("log", []) as Array).is_empty(), "o arquivo guarda o fim (paz) e a história")
	_ok(Rivalry.chapters(w, a, b).size() > 0 and Rivalry.chapters(w, a, b).size() <= Rivalry.ARCHIVE_LOG, "a página da rivalidade encerrada lê o arquivo")
	# Volta pelo save.
	Rivalry.add(w, a, b, 30.0, "provocação pública")
	var w2 := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	var a2 := w2.fighter(a.id)
	var b2 := w2.fighter(b.id)
	_ok(Rivalry.chapters(w2, a2, b2).size() == Rivalry.chapters(w, a, b).size(), "capítulos voltam pelo save")
	_ok(String(Rivalry.archived(a2, b.id).get("end", "")) == "paz", "o arquivo volta pelo save")
	# Presidente: o vídeo custa e esquenta.
	var o := Org.new_career("Liga Teste", "LT", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], 2027)
	var fs: Array = []
	for f: Fighter in o.fighters.values():
		if Org.eligible(o, f) and not f.retired:
			fs.append(f)
	var x: Fighter = fs[0]
	var y: Fighter = null
	for f: Fighter in fs:
		if f.division == x.division and f.id != x.id:
			y = f
			break
	Rivalry.add(o, x, y, 30.0, "provocação pública")
	var cash := o.user_team().balance
	var hx := Rivalry.heat(o, x, y)
	Rivalry.promo(o, x, y)
	_ok(is_equal_approx(o.user_team().balance, cash - Rivalry.PROMO_COST), "o vídeo custa %s" % Fmt.money(Rivalry.PROMO_COST))
	_ok(Rivalry.heat(o, x, y) > hx, "e esquenta a rivalidade")
	print("rivalry_test: %d falha(s)" % fails)
	quit(1 if fails > 0 else 0)
