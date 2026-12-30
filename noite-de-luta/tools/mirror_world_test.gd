extends SceneTree
## Espelho de carreira (3.49). Usa o codec de save em memória, sem tocar em
## carreiras do aparelho. Com --comparar também gera o Mundo Real da semente.
const Save := preload("res://scripts/autoload/game_manager.gd")
const Scout := preload("res://scripts/generation/scout_catalog.gd")
const Opening := preload("res://scripts/systems/opening_ranks.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _assert(ok: bool, what: String) -> void:
	print(("ok " if ok else "FALHA ") + what)
	if not ok:
		failures += 1


func _run() -> void:
	var menu := load("res://scripts/ui/screens/new_career_screen.gd")
	var config := {"real":false, "top":true, "role":"presidente", "funds":1, "seed":2027}
	var manager := "--empresario" in OS.get_cmdline_user_args()
	if manager:
		config.merge({"top":false, "role":"empresario", "name":"Clube do Porto", "short":"CDP", "city":"Recife",
			"nation":"BRA", "c1":Color.RED, "c2":Color.BLUE}, true)
	var start := Time.get_ticks_msec()
	var w: GameWorld = menu._make_world(config)
	print("Geração ", Time.get_ticks_msec()-start, " ms")
	_assert(MirrorWorld.is_mirror(w) and MirrorWorld.ready() and RealWorld.is_real(w), "carreira de " + config.role)
	_assert(not MirrorWorld.pending and not RealWorld.pending, "pedido consumido")
	if manager:
		_assert(w.league_short() == "VANTA" and w.user_team().name == config.name, "academia do jogador")
	else:
		_assert(w.plays_ufc() and w.league_short() == "VANTA" and w.user_team().name == "VANTA" and w.user_team().arena == "VANTA Forum", "presidência da VANTA")
	_assert(Leagues.short_of("vfl") == "SCL" and Leagues.short_of("zen") == "KAI", "ligas")
	_assert(RealOrgs.of_name("Iron Ward").get("id", "") == "cw" and Promotions.circuit_name("UEFA") == "Iron Ward", "circuito europeu")
	_assert(MirrorWorld.mask("VANTA 301: Karim Nurmatov vs. Iuri Toriba") == "VANTA 301: Karim Nurmatov vs. Iuri Toriba", "título já espelhado")
	_assert(MirrorBrands.mask("Assina com o UFC e volta ao UFC") == "Assina com a VANTA e volta à VANTA", "artigo da liga")
	var older := {"ev_count":{"_mirror":1, "_top":"AFC"}, "teams":[{"name":"AFC", "short":"AFC", "arena":"AFC Forum"}, {"name":"Lotus", "conf":"AFC"}],
		"news":[{"text":"Alan Peres vence no AFC 337"}, {"text":"AFC 6: Alabama Fighting Championship"}]}
	MirrorWorld.refit(older)
	_assert(older.teams[0] == {"name":"VANTA", "short":"VANTA", "arena":"VANTA Forum"} and older.teams[1].conf == "AFC" and older.ev_count._top == "VANTA"
		and older.news[0].text == "Alan Peres vence na VANTA 337" and older.news[1].text.begins_with("AFC 6"), "save com o nome antigo da liga: %s" % older)
	_assert(MirrorWorld.mask("UFC 321: Alex Pereira vs. Ilia Topuria") == "VANTA 321: Alan Peres vs. Iuri Toriba", "nomes em títulos")
	var names := {}
	var duplicates := []
	var old := []
	var photos := 0
	var fighters := 0
	var known := MirrorWorld._people
	for f: Fighter in w.fighters.values():
		var display := f.display_name().strip_edges()
		if names.has(display):
			duplicates.append(display)
		if known.has(display):
			old.append(display)
		if RealPhotos.eligible(f, w) or RealPhotos.has_photo(f,w):
			photos += 1
		names[display] = f.id
		if f.vida.has("espelho"):
			fighters += 1
	_assert(duplicates.is_empty(), "%d personagens, repetições %s" % [fighters, str(duplicates.slice(0,5))])
	_assert(old.is_empty() and photos == 0, "sem nome ou foto de origem %s" % str(old.slice(0,5)))
	_assert(names.has("Alan Peres") and names.has("Iuri Toriba") and names.has("Roni Garcia"), "atuais e lendas")
	_assert(names.has("Marat Magarov") and names.has("Marwan Magrabi"), "homônimos separados")
	_assert(Opening.ids(w,"M93").has(names.get("Alan Peres",-1)), "segundo peso do atleta")
	_assert(w.teams.values().all(func(t: Team): return not MirrorWorld._book.academias.has(t.name)), "academias")
	_assert(w.events.values().all(func(e: FightEvent): return MirrorBrands.mask(e.name) == e.name), "eventos")
	var al := w.fighter(names.get("Alan Peres",-1))
	_assert(al != null and RealBouts.has(al) and al.nickname == "Pedreira", "histórico e apelido")
	# 3.67: milhares de adversários só aparecem nas carreiras completas. Nenhum passa com o nome de origem.
	var leaked := []
	var shown := 0
	for f: Fighter in w.fighters.values():
		for b: Array in RealBouts.raw(f):
			shown += 1
			var alias := String(RealBouts.shown_bout(b)[2])
			if alias == String(b[2]).strip_edges() and alias != "Adversário não identificado" and not MirrorWorld._reverse.has(alias):
				leaked.append(alias)
	_assert(shown > 30000 and leaked.is_empty(), "%d lutas sem adversário de origem %s" % [shown, str(leaked.slice(0, 5))])
	var rows := Scout.find("Alan Peres")
	_assert(not rows.is_empty() and rows[0].name == "Alan Peres" and Scout.find("Alex Pereira").is_empty(), "busca espelhada")
	var profile := Scout.for_fighter(al)
	_assert(profile.get("name", "") == "Alan Peres" and not JSON.stringify(profile).contains("Alex Pereira"), "ficha esportiva")
	var before := w.to_dict()
	var store := Save.new()
	store.world = w
	var meta := store._meta()
	store.world = null
	store.free()
	var bytes := Save.encode(meta, before)
	var source := JSON.stringify([w.hall,w.title_history,w.league_past,w.awards,w.news])
	for literal in ["Alex Pereira","Ilia Topuria","Royce Gracie","UFC ","ONE Championship","PFL "]:
		_assert(not source.contains(literal),"história sem " + literal)
	var original := w
	RealWorld.sync(null)
	_assert(not MirrorWorld.active() and not RealWorld.active(), "fechar limpa os modos")
	var got := Save.decode(bytes)
	_assert(int(got.meta.get("mirror", 0)) == 1, "resumo do espaço")
	w = GameWorld.from_dict(got.data)
	RealWorld.sync(w)
	Promotions.ensure(w)
	_assert(MirrorWorld.ready() and w.fighter(al.id).display_name() == "Alan Peres" and w.league_short() == "VANTA", "reabertura pelo codec")
	_assert(w.champions == original.champions, "campeões no save")
	# O JSON lê os números como float. Conferir cada contador do cartel
	# pelo valor numérico, inclusive as vitórias e derrotas por método.
	var different := []
	for f: Fighter in original.fighters.values():
		var loaded := w.fighter(f.id)
		if loaded == null or loaded.display_name() != f.display_name() or not f.record.keys().all(func(k): return int(f.record[k]) == int(loaded.record.get(k, -1))):
			different.append(f.display_name())
	_assert(different.is_empty(), "nomes e cartéis no save, divergências %d %s" % [different.size(),str(different.slice(0,3))])
	if "--comparar" in OS.get_cmdline_user_args():
		config.real = true
		var real: GameWorld = menu._make_world(config)
		_assert(not MirrorWorld.active() and real.fighter(al.id).display_name() == "Alex Pereira" and Leagues.short_of("vfl") == "PFL", "volta ao modo real")
		_assert(Scout.for_fighter(real.fighter(al.id)).name == "Alex Pereira", "pesquisa volta ao nome original")
		_assert(real.fighters.size() == w.fighters.size() and real.champions == w.champions, "mesmas vagas e campeões")
		var diffs := 0
		for f: Fighter in original.fighters.values():
			var src := real.fighter(f.id)
			if src == null or src.record != f.record or src.attrs != f.attrs or src.team_id != f.team_id or src.division != f.division:
				diffs += 1
		_assert(diffs == 0, "diferenças esportivas %d" % diffs)
		_assert(real.rng.state == original.rng.state, "mesmo estado aleatório")
		RealWorld.sync(w)
	Career.advance_week(w,true)
	_assert(w.week == 1 and MirrorWorld.ready(), "semana simulada após reabrir")
	RealWorld.sync(null)
	print("Espelho · %d falhas" % failures)
	quit(1 if failures else 0)
