extends SceneTree
## Fases da carreira (Fase), pedidos e queixas (Pedidos) e o texto das matérias (Pauta, três vozes).
##
##   godot --headless --path . --script res://tools/carreira_viva_test.gd -- [--semanas=10] [--mundo=/tmp/w.json]

const Facts := preload("res://scripts/systems/combate_fatos.gd")
const Voices := preload("res://scripts/systems/combate_vozes.gd")

var _bad := 0
var _again := 0
var _said := {}


func _check(ok: bool, what: String) -> void:
	if ok:
		return
	_bad += 1
	push_error("FALHOU: " + what)


func _initialize() -> void:
	var weeks := 10
	var from := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--semanas="):
			weeks = int(a.substr(10))
		elif a.begins_with("--mundo="):
			from = a.substr(8)
	var w: GameWorld
	if from != "":
		w = GameWorld.from_dict(JSON.parse_string(FileAccess.get_file_as_string(from)))
	else:
		RealWorld.pending = true
		w = Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color.RED, Color.WHITE, 900000.0, 2027)
	w.tut["on"] = false
	Rankings.rebuild(w)
	for i in weeks:
		Career.advance_week(w, true)
		_paper(w)
	_phases(w)
	_manager(w)
	_promises(w)
	_world_kinds(w)
	_saved(w)
	var gm := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.WHITE, Org.START_FUNDS[1], 2027, "", "", true)
	gm.tut["on"] = false
	Rankings.rebuild(gm)
	for i in 2:
		Career.advance_week(gm, true)
	_president(gm)
	print("carreira viva: %d falhas" % _bad)
	quit(1 if _bad > 0 else 0)


## Texto que vai para a tela: sem marcador sobrando, sem espaço duplo, sem ponto dobrado.
func _text(t: String, where: String) -> void:
	_check(t.strip_edges() != "", where + ": vazio")
	for bad: String in ["%s", "%d", "{", "}", "|", "  ", "..", " ,", " .", "null", " em os ", " em as ", " em o ", " por o "]:
		_check(not t.contains(bad), "%s: «%s» em «%s»" % [where, bad, t.left(160)])


func _paper(w: GameWorld) -> void:
	for a: Dictionary in Combate.latest(w).get("a", []):
		var k := String(a.k)
		if k == "entrevista":
			continue
		_said[k] = int(_said.get(k, 0)) + 1
		_text(String(a.t), k)
		_text(String(a.l), k)
		# A repórter escreve curto: um fato e o que muda já bastam.
		_check((a.p as Array).size() >= (1 if k == "ano" or String(a.get("by", "")) == "livia" else 2), "%s com um parágrafo só: %s" % [k, a.t])
		for p: String in a.p:
			_text(p, k)


## Na liga, quando acabam os nomes sem pedido, um que já pediu volta com a ficha limpa.
func _fresh(w: GameWorld, i: int, league: bool, again := false) -> Fighter:
	var ids: Array = w.fighters.keys()
	ids.sort()
	var seen := 0
	var last: Fighter = null
	for id: int in ids:
		var f := w.fighter(id)
		if f.retired or not f.is_pro() or f.bout_id >= 0 or not f.injury.is_empty() or (f.vida.has("ped") and not again) or f.fights() < 6:
			continue
		if league and not Org.eligible(w, f):
			continue
		if w.rank_of(f) < 2 or f.history.is_empty():
			continue
		seen += 1
		last = f
		if seen > i:
			break
	if last == null and league and not again:
		return _fresh(w, (_again * 7) % 15, league, true)
	if again and last != null:
		_again += 1
		last.vida.erase("ped")
	return last


func _hire(w: GameWorld, f: Fighter) -> void:
	f.team_id = w.user_team_id
	f.contract = {"cut": 0.25, "fights": 4, "since": w.week}
	f.morale = 50.0


func _data(w: GameWorld, f: Fighter, kind: String) -> Dictionary:
	var o: Fighter = null
	for x: Fighter in w.fighters.values():
		if x.id != f.id and x.division == f.division and not x.retired and x.is_pro() and x.team_id != f.team_id:
			o = x
			break
	var champ := w.fighter(int(w.champions.get(f.division, -1)))
	match kind:
		"luta":
			return {"n": 22}
		"comissao":
			return {"cut": 0.25}
		"adversario", "revanche", "colega":
			return {"o": o.id}
		"disputa":
			return {"o": champ.id if champ != null else o.id}
		"juiz":
			return {"o": o.id, "b": -1}
		"treinador":
			return {"r": "wrestling"}
		"categoria":
			return {"to": WeightPlan.neighbor(f, 1) if WeightPlan.neighbor(f, 1) != "" else f.division}
		"adiantamento":
			return {"v": 10000}
		"bolsa":
			return {"k": 1.0}
		"casa":
			for ev: FightEvent in Org.upcoming_events(w):
				return {"ev": ev.id}
	return {}


func _manager(w: GameWorld) -> void:
	var n := 0
	for kind: String in ["luta", "comissao", "adversario", "revanche", "camp", "treinador", "categoria", "folga", "adiantamento", "colega", "disputa", "saida", "juiz"]:
		for i in 3:
			var f := _fresh(w, 5, false)
			if f == null:
				_check(false, "sem atleta para %s" % kind)
				return
			_hire(w, f)
			w.user_team().balance = 900000.0
			_ask(w, f, kind, i)
			n += 1
	print("pedidos na equipe: %d respostas" % n)


func _president(w: GameWorld) -> void:
	for kind: String in ["bolsa", "disputa", "luta", "card", "revanche", "juiz", "casa", "liberacao"]:
		for i in 3:
			var f := _fresh(w, 5, true)
			_check(f != null, "sem atleta da liga para %s" % kind)
			if f != null:
				_ask(w, f, kind, i)


func _ask(w: GameWorld, f: Fighter, kind: String, i: int) -> void:
	var rng := w.rng.state
	var data := _data(w, f, kind)
	if kind == "casa" and data.is_empty():
		return
	var d := Pedidos.open(w, f, kind, data)
	_check(not d.is_empty(), "abre %s" % kind)
	if d.is_empty():
		return
	_check(w.rng.state == rng, "%s não gasta sorteio do mundo" % kind)
	var where := "pedido %s" % kind
	_text(String(d["t"]), where)
	_text(String(d["x"]), where)
	_text(String(d["a"]["q"]), where)
	var opts: Array = d["o"]
	for o: Array in opts:
		_text(String(o[0]), where)
		_text(String(o[1]), where)
	if i >= opts.size():
		w.decisions.erase(d)
		return
	var said := Decisions.resolve(w, int(d["id"]), i)
	_text(said, "%s opção %d" % [where, i])
	_check(Decisions.find(w, "pedido", f.id).is_empty(), "%s sai da caixa" % kind)
	if not Pedidos.promise_of(f).is_empty():
		_text(Pedidos.promise_text(w, f), "promessa " + kind)


## Promessa quebrada custa moral e some; a de luta cumprida também some.
func _promises(w: GameWorld) -> void:
	var f := _fresh(w, 5, false)
	_hire(w, f)
	var d := Pedidos.open(w, f, "luta", {"n": 22})
	Decisions.resolve(w, int(d["id"]), 0)
	_check(String(Pedidos.promise_of(f).get("k", "")) == "luta", "promessa de luta de pé")
	var mood := f.morale
	(f.vida.ped.p as Dictionary)["until"] = w.week - 1
	Pedidos.week(w)
	_check(Pedidos.promise_of(f).is_empty(), "promessa vencida sai")
	_check(f.morale < mood, "promessa quebrada custa moral")
	f.vida["deve"] = 4000.0
	var cash := w.user_team().balance
	Pedidos.after_fight(w, f, 50000.0)
	_check(w.user_team().balance > cash and not f.vida.has("deve"), "adiantamento volta na bolsa")


## As queixas do mundo: os dois capítulos têm manchete e corpo.
func _world_kinds(w: GameWorld) -> void:
	for kind: String in ["bolsa", "disputa", "luta", "juiz", "revanche", "card", "liberacao"]:
		for st: String in ["aberta", "sim", "nao"]:
			var f := _fresh(w, 7, false)
			var data := _data(w, f, kind)
			var o := w.fighter(int(data.get("o", -1)))
			var q := {"wk": w.week if st == "aberta" else w.week - 5, "f": f.id, "k": kind, "o": int(data.get("o", -1)), "q": Pedidos.quote(f, kind, o.short_name() if o != null else ""),
				"due": w.week + 4, "st": st, "end": w.week}
			w.site["queixas"] = [q]
			var art := Voices.write(w, "queixa" if st == "aberta" else "resposta", Facts.queixa(w, f, q), {}, true)
			_check(not art.is_empty(), "queixa %s %s vira matéria" % [kind, st])
			if not art.is_empty():
				_text(String(art.t), "queixa " + kind)
				_text(String(art.l), "queixa " + kind)
				for p: String in art.p:
					_text(p, "queixa " + kind)
	w.site["queixas"] = []


func _phases(w: GameWorld) -> void:
	var causes := {"salto": ["academia", "derrota", "tarde", "camp", "jovem"], "voando": ["serie", "cinturao"], "renasceu": ["academia", "zebra"], "ma_fase": ["queda", "serie"],
		"acomodou": ["cinturao", "dinheiro"], "estagnou": ["igual"], "desgaste": ["nocautes", "idade"], "cabeca": ["familia", "contrato", "justica"]}
	var i := 10
	for k: String in causes:
		_check(Fase.KINDS.has(k), "fase %s" % k)
		for key: String in Fase.fight_mods_of(k):
			_check(Fighter.ATTRS.has(key), "atributo %s em %s" % [key, k])
		for c: String in causes[k]:
			i += 1
			var f := _fresh(w, i, false)
			var o := w.fighter(int((f.history.back() as Dictionary).get("opp", -1)))
			Fase.start(w, f, k, c, f.team_id if c == "academia" else (o.id if o != null else -1))
			_check(Fase.kind(f) == k and Fase.label(f) != "", "começa %s" % k)
			_text(Fase.why(w, f), "causa %s:%s" % [k, c])
			var art := Voices.write(w, "fase", Facts.fase(w, f), {}, true)
			_check(not art.is_empty(), "fase %s vira matéria" % k)
			for t: String in [art.get("t", ""), art.get("l", "")] + (art.get("p", []) as Array):
				_text(t, "virada %s" % k)
			_check(CareerTimeline.items(w, f).any(func(e: Dictionary) -> bool: return String(e.title) == Fase.label(f)), "%s na linha do tempo" % k)
			Fase.finish(w, f)
			_check(Fase.kind(f) == "" and is_equal_approx(Fase.train_k(f), 1.0), "termina %s" % k)


func _saved(w: GameWorld) -> void:
	var f := _fresh(w, 5, false)
	_hire(w, f)
	Fase.start(w, f, "salto", "camp")
	var d := Pedidos.open(w, f, "luta", {"n": 22})
	Decisions.resolve(w, int(d["id"]), 0)
	var g := _fresh(w, 5, false)
	_hire(w, g)
	Pedidos.open(w, g, "camp", {})
	var back := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	var f2 := back.fighter(f.id)
	_check(Fase.kind(f2) == "salto" and Fase.why(back, f2) == Fase.why(w, f), "fase volta do save")
	_check(Pedidos.promise_text(back, f2) == Pedidos.promise_text(w, f), "promessa volta do save")
	var d2 := Decisions.find(back, "pedido", g.id)
	_check(not d2.is_empty(), "pedido aberto volta do save")
	if not d2.is_empty():
		_text(Decisions.resolve(back, int(d2["id"]), 2), "responde depois de reabrir")
	Career.advance_week(back, true)
	print("matérias lidas: ", _said)
