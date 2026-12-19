extends SceneTree
## godot --headless --path . --script res://tools/ufc_start_probe.gd

const Opening := preload("res://scripts/systems/opening_ranks.gd")
var failures := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		print("FALHA ", what)
		failures += 1


func _audit(w: GameWorld, rankings: Dictionary, profiles: Dictionary) -> void:
	_check(not w.champions.has("F66") and Promotions.roster(w,"F66").is_empty(), "pena feminino só nos circuitos")
	_check(Promotions.divisions(w).size() == 11, "categorias vigentes")
	var checked := {}
	var top := 0
	var contracts := 0
	for div: String in rankings:
		var ids: Array = [w.champions[div]]
		ids.append_array(Opening.ids(w, div))
		var positions: Array = rankings[div]
		for i in positions.size():
			var f := w.fighter(int(ids[i]))
			_check(f.display_name().strip_edges() == positions[i].ficha, "%s %d %s ≠ %s" % [div, i, f.display_name(), positions[i].ficha])
			_check(Org.eligible(w, f) and Promotions.on_roster(w, f), "sem contrato ou inelegível " + f.display_name())
			top += 1
		var roster := Promotions.roster(w, div)
		_check(roster.size() == int(w.event_counters.get("_ufc_slots_" + div, 0)), "vagas " + div)
		var tiers := [0,0]
		for other: Fighter in w.in_division(div):
			if other.is_pro() and not Leagues.signed(other) and not Promotions.on_roster(w, other):
				var tier := Rankings.tier_of(w,other)
				if tier < 2:
					tiers[tier] += 1
		_check(tiers.min() >= 10, "circuitos sem vagas " + div + str(tiers))
		contracts += roster.size()
		for f: Fighter in roster:
			var key := RealPhotos.slug(f.first, f.last)
			_check(profiles.get(key, {}).get("status") == "ativo" and not Leagues.signed(f), "contrato indevido " + key)
	for f: Fighter in w.fighters.values():
		if not RealWorld.is_real_fighter(f):
			continue
		var key := RealPhotos.slug(f.first, f.last)
		if not profiles.has(key):
			# Regional, ONE e promessa: sem ficha do UFC por desenho, e fora do UFC na largada.
			if f.vida.has("liga_real") or f.vida.has("promessa"):
				_check(not Promotions.on_roster(w, f), "fora da lista e com contrato no UFC " + key)
			else:
				_check(Leagues.org_of(f) == "vfl", "sem ficha e fora da PFL " + key)
			continue
		_check(not checked.has(key), "duplicado " + key)
		checked[key] = true
		var bio: Dictionary = profiles[key]
		var r := f.record
		var line := "%d-%d-%d" % [r.w, r.l, r.d]
		if Leagues.org_of(f) == "vfl":
			var info: Dictionary = DataDB._load("res://data/world/perfis_ligas.json").atletas.get(key, {})
			_check(info.get("liga") == "PFL" and bio.status == "inativo" and not Promotions.on_roster(w, f), "transferência " + key)
			_check(info.has("cartel") and line == "%d-%d-%d" % info.cartel.slice(0, 3), "cartel da nova liga " + key)
			continue
		_check(bio.cartel == line, "%s %s ≠ %s" % [key, line, bio.cartel])
		# Estreante sem luta no UFC ainda (3.43): sem "ultimas", a sequência vem da carreira de fora.
		if not (bio.ultimas as Array).is_empty():
			var expected := int({"V": 1, "D": -1}.get(bio.ultimas[0].res, 0))
			_check(signi(f.streak) == expected, "sequência " + key)
		_check(f.retired == (bio.status == "aposentado"), "aposentadoria " + key)
		_check(Promotions.on_roster(w,f) == (bio.status == "ativo"), "contrato " + key)
		if bio.status == "ativo":
			_check(Org.eligible(w, f) and Rankings.tier_of(w,f) == 2, "contratado fora da liga " + key)
		if bio.status != "ativo":
			_check(not Org.eligible(w, f), "inativo elegível no presidente " + key)
	_check(top == 176 and checked.size() == profiles.size() and contracts == 685, "faltam fichas ou posições")
	print("%s · %d fichas · %d posições · %d contratos nas %d categorias" % [w.role, checked.size(), top, contracts, rankings.size()])


func _initialize() -> void:
	AppSettings.real_ufc = true
	if RealWorld.has_user_file():
		print("Use um perfil de teste sem elenco importado.")
		quit(1)
		return
	var source := JSON.stringify(RealWorld.doc())
	var rankings: Dictionary = DataDB._load(RealWorld.UFC_RANKINGS).categorias
	var profiles: Dictionary = DataDB._load(RealWorld.UFC_PROFILES).atletas
	RealWorld.pending = true
	var w := Career.new_career("Teste", "TST", "BRA", "Recife", Color.RED, Color.BLUE, 250000, 2027)
	_audit(w, rankings, profiles)
	RealWorld.pending = true
	w = Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLUE, 20000000, 8, "Las Vegas", "", true)
	Rankings.rebuild(w)
	_audit(w, rankings, profiles)
	_check(JSON.stringify(RealWorld.doc()) == source, "arquivo de origem alterado")
	print("Falhas ", failures)
	quit(1 if failures else 0)
