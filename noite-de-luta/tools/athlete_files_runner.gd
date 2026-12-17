extends Node
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=athlete_files_runner
var out_dir := "user://perfis_mma"
var failures := 0
var checks := 0
var headless := DisplayServer.get_name() == "headless"


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func _shot(label: String, page: BaseScreen) -> void:
	for i in (2 if headless else 7):
		await get_tree().process_frame
	if not headless:
		for i in 1200:
			if Portraits.pending() == 0:
				break
			await get_tree().process_frame
		await get_tree().create_timer(0.28).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join(label + ".png"))
	var sc := page.scroll()
	_check(sc.get_h_scroll_bar().max_value <= sc.size.x + 2, label + " não cabe na tela")
	print(label)


const Book := preload("res://scripts/systems/athlete_book.gd")
const SUBJECTS := ["rose-namajunas", "valentina-shevchenko", "alex-pereira", "charles-oliveira",
	"ilia-topuria", "islam-makhachev", "alexa-grasso", "natalia-silva"]


func _verify(rows: Dictionary) -> void:
	var counts := {"UFC":0, "PFL":0, "ONE":0}
	var bouts := 0
	for key: String in rows:
		var row: Dictionary = rows[key]
		var b: Dictionary = row.facts
		counts[b.liga] += 1
		if b.liga == "ONE":
			_check(row.entry.is_empty() and b.escopo == "ONE", key + " escopo")
		elif b.liga == "PFL":
			_check(row.entry.has("pfl"), key + " sem atleta")
		if not row.entry.is_empty():
			var prior: Dictionary = row.entry.duplicate(true)
			var current := Book.opening(row.entry)
			_check(row.entry == prior, key + " alterou o elenco")
			if b.has("vitorias"):
				_check(current.nocautes == b.vitorias[0] and current.finalizacoes == b.vitorias[2], key + " métodos")
			if b.has("ufcstats"):
				_check(current.ufcstats == b.ufcstats, key + " identidade")
		if b.has("vitorias"):
			_check(b.vitorias.reduce(func(a, n): return a + n, 0) == b.cartel[0], key + " vitórias")
		if b.has("lutas"):
			bouts += b.lutas
			for values: Array in [b.alvo, b.posicao]:
				_check(values.reduce(func(a, n): return a + n, 0) == b.golpes[0], key + " acertos")
			_check(b.quedas[0] <= b.quedas[1] and b.golpes[0] <= b.golpes[1], key + " tentativas")
	_check(counts == {"UFC":683, "PFL":74, "ONE":60}, str(counts))
	_check(bouts == 5692, str(bouts) + " participações")
	print(counts, " · ", bouts, " participações")


func _ready() -> void:
	if headless:
		Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	AppSettings.real_ufc = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	UIManager.push("perfis_mma")
	var page = UIManager.current()
	_verify(page.rows)
	await _shot("catalogo", page)
	page._search("natalia silva")
	_check(page.hits.size() == 1 and page.hits[0].key == "natalia-silva", "busca com acentos")
	page._select("UFC")
	page._filter("studio")
	_check(page.hits.size() == SUBJECTS.size(), "visuais revisados")
	for league: String in ["PFL","ONE","UFC"]:
		page._select(league)
		var total: int = page.hits.size()
		page._filter(page.hits[0].category)
		_check(page.hits.size() > 0 and page.hits.size() < total, "filtro " + league)
		await _shot(league, page)
	for key: String in SUBJECTS + ["mitch-mckee","anatoly-malykhin","adriano-moraes","dan-ige"]:
		page._open(key)
		var card = UIManager.current()
		await _shot(key, card)
		if key in SUBJECTS:
			card._pick("visual")
			await _shot(key + "-visual", card)
		if key in ["islam-makhachev","valentina-shevchenko"]:
			card._pick("ground")
			await _shot(key + "-controle", card)
		if key in ["alex-pereira","ilia-topuria"]:
			card._pick("strikes")
			await _shot(key + "-golpes", card)
		UIManager.back()
		await get_tree().process_frame
		_check(UIManager.current() == page and page.weight != "", "filtro se perdeu")
	print("Perfis reais · %d verificações · %d falhas" % [checks, failures])
	get_tree().quit(1 if failures else 0)
