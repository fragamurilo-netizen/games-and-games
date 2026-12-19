extends SceneTree
## godot --headless --script res://tools/academias_test.gd
## Diretório de dados de usuário vazio para não carregar listas personalizadas.
const Gyms := preload("res://scripts/systems/real_gyms.gd")
var failures := 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, message: String) -> void:
	print("OK " if ok else "FALHA ", message)
	if not ok:
		failures += 1


func _run() -> void:
	AppSettings.real_ufc = true
	if RealWorld.has_user_file():
		push_error("Use um diretório de dados de teste vazio")
		quit(1)
		return
	var blank := GameWorld.new()
	Gyms.opening(blank)
	_check(blank.teams.is_empty() and blank.event_counters.is_empty(), "Ficção original preservada")
	var index := Gyms.directory()
	_check(index.size() >= 700, "Academias catalogadas · %d" % index.size())
	RealWorld.pending = true
	var w := WorldGenerator.generate(2027)
	var ids := {}
	var teams := {}
	var bindings := 0
	var failures_on_open := []
	var roster := []
	var athlete: Fighter
	var nerds := Gyms.team_for(w, "Fighting Nerds")
	_check(nerds != null and nerds.nation == "BRA" and nerds.city == "São Paulo", "Equipe em São Paulo")
	for team: Team in w.teams.values():
		if index.has(team.name):
			teams[team.id] = team.name
	for f: Fighter in w.fighters.values():
		ids[f.id] = f.team_id
		if f.retired:
			continue
		var name := Gyms.at_opening(w, f)
		if name != "":
			bindings += 1
		if name != teams.get(f.team_id, ""):
			failures_on_open.append(f.display_name())
		if f.team_id == nerds.id:
			roster.append(f.display_name())
		if f.display_name() == "Carlos Prates":
			athlete = f
	_check(failures_on_open.is_empty(), "Filiados sem vínculo · " + str(failures_on_open.slice(0,10)))
	_check(bindings > 900 and teams.size() > 450, "%d atletas em %d academias" % [bindings, teams.size()])
	print("NERDS ", roster)
	_check(["Carlos Prates","Caio Borralho","Jean Silva","Cezary Oleksiejczuk"].all(func(n): return n in roster), "Núcleo Fighting Nerds")
	_check("Maurício Ruffy" not in roster, "Vínculo histórico preservado")
	_check(Gyms.links(w, History.fighter_of(w,"anderson")).size() == 3, "Passagens de Anderson Silva")
	_check(Gyms.links(w, athlete).any(func(item): return item.gym == "Vale Top Team" and item.kind == "historia"), "Base adicional de Prates")
	var state := w.rng.state
	var alt := Gyms.team_for(w, "City Kickboxing")
	athlete.team_id = alt.id
	Gyms.opening(w)
	_check(w.rng.state == state and athlete.team_id == alt.id, "Não reescrever uma transferência")
	var loaded := GameWorld.from_dict(w.to_dict())
	_check(loaded.fighter(athlete.id).team_id == alt.id and Gyms.at_opening(loaded, loaded.fighter(athlete.id)) == "Fighting Nerds", "Abertura separada da carreira ao recarregar")
	loaded = null
	w = null
	MirrorWorld.pending = true
	var other := WorldGenerator.generate(2027)
	var mismatch := 0
	for f: Fighter in other.fighters.values():
		if int(ids.get(f.id, -999)) != f.team_id:
			mismatch += 1
	_check(other.rng.state == state and mismatch == 0, "Mesma semente e equipes · divergências %d" % mismatch)
	_check(not Gyms.available(other) and Gyms.links(other,other.fighter(athlete.id)).is_empty(), "Sem nomes no espelho")
	_check(teams.keys().all(func(id): return other.team(id).name == index[teams[id]].mirror), "Academias espelhadas")
	print("ACADEMIAS · %d falhas" % failures)
	quit(1 if failures else 0)
