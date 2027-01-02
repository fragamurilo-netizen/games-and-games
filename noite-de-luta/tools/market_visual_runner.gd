extends "res://tools/ranking_event_layout_runner.gd"
## Use um XDG_DATA_HOME de teste vazio em cage-test.XXXXXX.
const Board := preload("res://scripts/systems/ufc_market.gd")
const Series := preload("res://scripts/systems/rival_series.gd")
const Radar := preload("res://scripts/systems/division_radar.gd")


func _ready() -> void:
	if not OS.get_user_data_dir().contains("/cage-test.") or GameManager.any_save():
		push_error("Use um perfil de teste vazio.")
		get_tree().quit(1)
		return
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(5)
	await UIManager.screens_ready()
	UIManager.goto("menu")
	await _frames()
	await _capture("oliveira")
	if "--pc" not in OS.get_cmdline_user_args():
		await _tap("Próxima capa")
		await _capture("islam")
		await _tap("Próxima capa")
		await _capture("valentina")
	AppSettings.real_ufc = true
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLACK, 50000000., 2027, "Las Vegas", "UFC APEX", true)
	Tutorial.skip(w)
	GameManager.world = w
	RealWorld.sync(w)
	var seed_state := w.rng.state
	UIManager.goto("talentos", {"ufc":true})
	await _frames()
	for key: String in ["open","watch","back","real"]:
		UIManager.current().call("_filter", key)
		await _frames()
		var hits: Array = UIManager.current().get("hits")
		print(key, " · ", hits.size())
		if key != "back":
			_check(not hits.is_empty(), key)
		if key == "open":
			for row: Dictionary in hits:
				_check(Board.Market.proposal_reason(w,w.fighter(row.id)).is_empty(), "Proposta válida")
		await _capture(key)
	var targets: Array = UIManager.current().get("hits")
	if not targets.is_empty():
		var prospect := w.fighter(int(targets[0].id))
		UIManager.current().call("_follow",prospect)
		await _frames()
		UIManager.current().call("_filter", "tracked")
		await _frames()
		_check(UIManager.current().get("hits").size() == 1, "Atleta seguido")
		await _capture("seguindo")
	UIManager.goto("rankings", {"div":"M70","radar":true})
	await _frames()
	await _tap("Sem lutar")
	await _capture("inativos")
	await _tap("Fotos")
	_check(UIManager.has_modal() and not RealPhotoFetcher.running(), "Confirma antes de baixar a lista")
	UIManager.close_modal()
	await _tap("Só disponíveis")
	await _tap("Merecem chance")
	await _capture("chance")
	for d: Dictionary in Radar.opportunities(w,"M70","league","chance",false):
		_check(Matchmaker.ready_to_book(w,d.fighter) and w.rank_of(d.fighter) != 0, "Sem compromisso")
	UIManager.goto("rivalidade")
	await _frames()
	await _tap("Séries")
	await _capture("series")
	var pairs := Series.pairs(w)
	for pair: Array in pairs:
		var dates := {}
		for h: Dictionary in pair[2].history:
			if h.has("event_date"):
				_check(not dates.has(h.event_date), "Mesmo duelo em duas fontes")
				dates[h.event_date] = true
	if not pairs.is_empty():
		UIManager.push("rivalidade", {"a":pairs[0][0].id,"b":pairs[0][1].id})
		await _frames()
		await _capture("rivais")
	_check(w.rng.state == seed_state, "Consulta sem sorteio")
	var champ := w.fighter(w.champions.M70)
	_check(Portrait.missing_group(w, [champ, champ, Fighter.new()]).size() == 1, "Uma busca por atleta real sem foto")
	w.title_history.erase("M70")
	Promotions.release(w, champ, "dispensa de teste")
	_check(Org.vacancy_text(w,"M70").contains("dispensa de teste"), "Motivo sem histórico")
	_check(Board.rows(w,"left","M70").front().id == champ.id, "Registro da saída")
	_check(not Board.rows(w,"back","M70").any(func(row): return row.id == champ.id), "Carência")
	UIManager.goto("org", {"div":"M70"})
	await _frames()
	await _capture("vaga")
	# A foto de domínio público já incluída no menu serve de teste offline.
	for f: Fighter in w.in_division("M70"):
		if RealPhotos.slug(f.first, f.last) != "ilia-topuria":
			continue
		var img := (load("res://assets/ui/menu/ilia-topuria.jpg") as Texture2D).get_image()
		_check(RealPhotos.save_for(f.first, f.last, img).is_empty(), "Foto local")
		_check(Portrait.missing_group(w, [f]).is_empty(), "Preserva foto existente")
		_check(Portraits.spec_of(w, f).has("photo"), "Foto no retrato")
		await _capture("retrato")
		break
	UIManager.goto("talentos", {"view":"ufc","focus":"left"})
	await _frames()
	await _capture("saida")
	var a := Fighter.new()
	var b := Fighter.new()
	a.id = 900001
	b.id = 900002
	for code: String in ["V","V","SR","V"]:
		a.history.append({"res":code,"week":0,"opp":b.id})
	var series := Series.read(w,a,b)
	_check(series.title == "Freguesia" and series.wins == 3, "Série sem resultado anulado")
	a.history.pop_back()
	_check(Series.read(w,a,b).title == "Nêmesis", "Duas vitórias")
	a.history[1].res = "D"
	_check(Series.read(w,a,b).title == "Série empatada", "Desempate")
	print("Mercado · %d falhas" % fails)
	get_tree().quit(1 if fails else 0)
