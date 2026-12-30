extends Node
## godot --headless --script res://tools/design_shots.gd -- --runner=arquivo_mma_runner
## Pasta de usuário vazia. Exercita a navegação e o save, sem avançar a semana.

const Archive := preload("res://scripts/systems/fight_archive.gd")
const Routes := preload("res://scripts/ui/components/archive_routes.gd")
var out_dir := ""
var failed := 0
var mirror := "--arquivo-espelho" in OS.get_cmdline_user_args()
const ORIGINAL := ["Anderson Silva", "Chael Sonnen", "Dana White", "Royce Gracie", "Pride Fighting Championships", "Bellator", "Strikeforce", "UFC", "Sherdog", "UFCStats"]


func _check(ok: bool, note: String) -> void:
	print(("ok " if ok else "FALHA ") + note)
	if not ok:
		failed += 1


func _frames() -> void:
	for i in 5:
		await get_tree().process_frame


func _tap(label: String) -> void:
	for b: Button in UIManager.current().find_children("*", "Button", true, false):
		if b.text == label or b.accessibility_name == label:
			b.pressed.emit()
			await _frames()
			_check(true, "Toque · " + label)
			return
	_check(false, "Botão ausente · " + label)


func _check_width(label: String) -> void:
	var page := UIManager.current()
	_check(page.content().get_combined_minimum_size().x <= page.scroll().size.x + 3, "largura · " + label)
	if DisplayServer.get_name() != "headless" and out_dir != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("arquivo-" + label + ".png"))


func _no_sources(label: String) -> void:
	if not mirror:
		return
	var found := []
	for n: Node in UIManager.current().find_children("*", "Control", true, false):
		if n is Label or n is Button:
			for source: String in ORIGINAL:
				if String(n.text).to_lower().contains(source.to_lower()):
					found.append(n.text)
	_check(found.is_empty(), "sem fonte real · " + label + " " + str(found.slice(0, 3)))


func _archive_check(w: GameWorld, anderson: Fighter, chael: Fighter) -> void:
	var fights := PastFights.of(w, anderson)
	var pair := fights.filter(func(h: Dictionary) -> bool: return int(h.opp) == chael.id and h.title)
	_check(pair.size() == 2 and fights.size() == 46, "cartel profissional no sistema de histórico")
	_check(PastFights.of(w, chael).size() == 49 and chael.fights() == 49, "cartel de Sonnen na carreira")
	_check(anderson.last_fight_week == RealBouts.week_of("2020-10-31"), "última luta de Silva")
	var page := Archive.fights("s:1356", w)
	_check(page.any(func(b: Array) -> bool: return b[2] == chael.display_name()), "arquivo usa o nome do mundo")
	if mirror:
		_check(MirrorWorld.is_mirror(w) and MirrorWorld.ready(), "carreira espelhada aberta")
		_check(anderson.display_name() != "Anderson Silva" and chael.display_name() != "Chael Sonnen", "dupla de nomes alternativos")
		_check(String(pair[0].event).begins_with("VANTA 117"), "edição antiga espelhada")
		_check(RecordBook.fighter_named(w, "Anderson Silva") == anderson, "recorde ligado ao personagem")
		var extras := [History.org(w), History.eras(w), History.tournaments(w), History.organizations(w), History.bio(w, anderson)]
		var visible := str(extras)
		_check(not ORIGINAL.any(func(src: String) -> bool: return visible.contains(src)), "crônicas adaptadas")


func _ready() -> void:
	if GameManager.any_save() or FileAccess.file_exists(Archive.FAVORITES):
		push_error("Use um perfil de teste vazio.")
		get_tree().quit(1)
		return
	AppSettings.no_rigs = true
	AppSettings.reduce_motion = true
	AppSettings.real_ufc = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames()
	await UIManager.screens_ready()
	var sonnen := {"key":"s:4112", "name":"Chael Sonnen"}
	_check(Archive.fights(sonnen.key).size() == 49 and Archive.fights("s:1356").size() == 46, "cartéis completos")
	var duels := Archive.fights("s:1356").filter(func(b: Array) -> bool: return b[9] == sonnen.key)
	_check(duels.size() == 2 and duels[0][0] == "2010-08-07" and duels[1][0] == "2012-07-07", "UFC 117 e UFC 148")
	_check(duels.all(func(b: Array) -> bool: return int(b[8]) == 1 and b[10] == "M84"), "cinturão dos médios nos dois encontros")
	_check(Archive.by_name("Chael Sonnen", "Copa", true).key.begins_with("b:"), "homônimo em universo fictício")
	_check(Archive.toggle(null, sonnen) and Archive.is_followed(null, sonnen), "favorito sem carreira")
	_check(Archive.toggle(null, sonnen) and not Archive.is_followed(null, sonnen), "desfazer favorito sem carreira")
	var library := Archive.index(null)
	var keys := {}
	for row: Dictionary in library:
		keys[row.key] = true
	_check(library.size() == keys.size() and library.size() > 7500, "índice sem chaves repetidas · " + str(library.size()))
	_check(keys.has("l:AJ|McKee") and keys.has("s:1356") and keys.has("s:4112"), "arquivo inclui outras ligas")
	var scout := Archive.sample("s:1356")
	var meeting: Array = scout.recent.filter(func(b: Array) -> bool: return b[0] == "2012-07-07")[0]
	var other := Archive.opponent("s:1356", "Anderson Silva", Archive.scout_bout(meeting))
	_check(other.key == sonnen.key, "rival da pesquisa pelo confronto inverso")
	RealWorld.pending = true
	MirrorWorld.pending = mirror
	var w := Career.new_career("Teste", "TST", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, 2027)
	var anderson := History.fighter_of(w, "anderson")
	var chael := History.fighter_of(w, "sonnen")
	sonnen.name = chael.display_name()
	_archive_check(w, anderson, chael)
	_check(chael != null and chael.retired and not Matchmaker.bookable(w, chael), "Sonnen no arquivo, fora do matchmaking")
	_check(anderson != null and anderson.retired and anderson.title_defenses == 10, "Silva mantém suas defesas")
	_check(Archive.fighter(w, Archive.opponent("s:1356", anderson.display_name(), duels[0]).key) == chael, "ida ao rival")
	for key: String in ["mcgregor", "garbrandt", "arquivo_jorge_masvidal", "rda"]:
		var f := History.fighter_of(w, key)
		_check(f != null and w.fighters.values().filter(func(x: Fighter) -> bool: return x.display_name() == f.display_name()).size() == 1, "identidade única · " + key)
	var rng_before := w.rng.state
	var population := w.fighters.size()
	var rows := Archive.index(w)
	_check(rows.size() > 4600 and rows.any(func(r: Dictionary) -> bool: return r.get("free", false)), "arquivo e atletas sem contrato")
	_check(rows.filter(func(r: Dictionary) -> bool: return r.name == sonnen.name).size() == 1, "Sonnen sem duplicata")
	if not mirror:
		var alex := History.fighter_of(w, "pereira")
		var entries := rows.filter(func(row): return row.name == "Alex Pereira")
		_check(entries.size() == 1 and Archive.fighter(w, entries[0].key) == alex, "Alex Pereira sem segunda ficha")
		_check(Routes.catalog_fighter(w, "alex-pereira") == alex, "ID histórico de Pereira")
		_check(Routes.published_fighter(w, {"key":"alex-pereira","entry":{"ufcstats":"e5549c82bfb5582d"}}) == alex, "ID de Pereira no elenco")
	var missing := Archive.from_history(w, chael, {"opp":-1,"opp_name":anderson.display_name(),"week":-15,"res":"D","event":"Exibição"})
	_check(Archive.fighter(w, missing.key) == null, "homônimo sem vínculo preservado")
	_check(Archive.toggle(w, missing) and Archive.toggle(w, sonnen), "segue nome avulso e lenda")
	var back := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	_check(Archive.is_followed(back, missing) and Archive.is_followed(back, sonnen), "favoritos após recarregar")
	_check(rng_before == w.rng.state and population == w.fighters.size(), "leitura não muda sorteio nem elenco")
	GameManager.use_slot(3)
	GameManager.start_career(w)
	get_tree().root.size = Vector2i(320, 844)
	UIManager.goto("history")
	await _frames()
	await _tap("Histórico de lutas")
	if UIManager.current().screen_name == "real_catalog":
		var field: LineEdit = UIManager.current().find_children("*", "LineEdit", true, false)[0]
		field.text = sonnen.name if mirror else "Sönnen"
		field.text_changed.emit(field.text)
		await _frames()
		await _check_width("busca")
		await _tap(sonnen.name)
		_check(UIManager.current().screen_name == "fighter" and int(UIManager.current().params.id) == chael.id, "busca abre ficha da carreira")
	UIManager.push("fighter", {"id":anderson.id, "tab":"carreira"})
	await _frames()
	await _tap("Ver as 46 lutas")
	_no_sources("perfil")
	await _tap(sonnen.name)
	_check(int(UIManager.current().params.id) == chael.id, "rival clicável no histórico")
	Routes.show(missing)
	await _frames()
	await _check_width("adversario")
	UIManager.push("real_catalog", {"archive":sonnen})
	await _frames()
	_check(UIManager.current().screen_name == "fighter" and int(UIManager.current().params.id) == chael.id, "atalho de arquivo usa ficha de carreira")
	await _check_width("ficha")
	_no_sources("arquivo")
	if mirror:
		for target: Array in [["history","eras"], ["history","lutas"], ["legacy","hall"], ["legacy","recordes"], ["combate","ligas"]]:
			UIManager.push(target[0], {"tab":target[1]})
			await _frames()
			_no_sources(target[1])
	GameManager.close_career()
	main.queue_free()
	await _frames()
	print("ARQUIVO · falhas ", failed)
	get_tree().quit(1 if failed else 0)
