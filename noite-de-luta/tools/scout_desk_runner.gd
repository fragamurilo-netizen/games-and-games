extends Node
## A aba Olheiros, o relatório novo e a nota nas listas, no empresário e no presidente.
## xvfb-run -a godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=scout_desk_runner
## (headless também roda: só confere, sem salvar imagem).
var out_dir := "user://olheiros"
var prefix := ""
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
		get_viewport().get_texture().get_image().save_png(out_dir.path_join(prefix + label + ".png"))
	var sc := page.scroll()
	_check(sc.get_h_scroll_bar().max_value <= sc.size.x + 2, label + " não cabe na tela")
	print(label)


func _hire(w: GameWorld, q: float) -> void:
	var cands: Array = w.staff_market.filter(func(s: Dictionary) -> bool: return String(s.get("role", "")) == "olheiro")
	_check(not cands.is_empty() and StaffMarket.hire(w, cands[0]) == "", "contrata olheiro")
	w.user_team().staff_of("olheiro")["quality"] = q


func _ready() -> void:
	if headless:
		Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	# Empresário com olheiro bom, rede na Europa e um pedido em andamento.
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color.RED, Color.BLACK, 250000, 2027)
	GameManager.world = w
	_hire(w, 74.0)
	ScoutNetwork.toggle_focus(w, "UEFA")
	for i in 10:
		Career.advance_week(w, true)
	ScoutNetwork.order(w, "M70", "promessa", "")
	var some: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.is_pro())
	for f: Fighter in some.slice(0, 3):
		w.toggle_follow(f)
	UIManager.goto("hub")
	var state := w.rng.state
	UIManager.push("talentos", {"view": "olheiros"})
	var page = UIManager.current()
	_check(page.view == "olheiros", "abre na aba Olheiros")
	await _shot("01-olheiros", page)
	page.scroll().scroll_vertical = 1500
	await _shot("02-olheiros-rede", page)
	var chart: Control = page.find_child("TargetMap", true, false)
	_check(chart != null, "mapa de alvos")
	if chart != null:
		page.scroll().ensure_control_visible(chart)
		await _shot("02b-mapa-de-alvos", page)
	_check(state == w.rng.state, "a aba não sorteia")
	# Novo pedido (modal).
	var scout_desk := load("res://scripts/ui/components/scout_desk_kit.gd")
	ScoutNetwork.briefs(w).clear()
	scout_desk._new_brief(w, page.refresh, {"div": "M77", "perfil": "pronto"})
	await _shot("03-novo-pedido", page)
	UIManager.close_modal()
	# Lista com notas e o relatório de uma indicação.
	page._section("radar")
	page._filter("free")
	await _shot("04-radar-notas", page)
	var finds: Array = scout_desk.live_finds(w)
	_check(not finds.is_empty(), "indicações na aba")
	var target: Fighter = w.fighter(int(finds[0].id)) if not finds.is_empty() else some[0]
	page._open(target.id)
	await _shot("05-relatorio", UIManager.current())
	UIManager.current().scroll().scroll_vertical = 700
	await _shot("06-relatorio-riscos", UIManager.current())
	UIManager.current().scroll().scroll_vertical = 1400
	await _shot("06b-dossie", UIManager.current())
	# O dossiê: a faixa fecha com o conhecimento e nada passa dos limites da escala.
	var dossier := load("res://scripts/systems/scout_dossier.gd")
	var old := target.known
	var wide: Dictionary = dossier.build(w, target)
	target.known = 1.0
	var full: Dictionary = dossier.build(w, target)
	target.known = old
	_check((wide.areas as Array).size() == 5 and (wide.path as Array).size() == 6, "dossiê completo")
	for i in 5:
		_check(wide.areas[i].hi - wide.areas[i].lo >= full.areas[i].hi - full.areas[i].lo, "a faixa fecha com o conhecimento")
	for step: Dictionary in wide.path + full.path:
		_check(step.lo <= step.mid + 0.01 and step.mid <= step.hi + 0.01 and step.hi <= 99.5, "projeção em ordem")
	_check((full.unknown as Array).is_empty() and String(full.beat) != "", "com tudo visto não falta nada")
	_check(state == w.rng.state, "o relatório não sorteia")
	UIManager.back()
	page._goto("reports", "finds")
	_check(not page.hits.is_empty(), "filtro de indicações")
	# Sem olheiro: só o cabeçalho, o botão de contratar, destaques e a dica.
	var w2 := Career.new_career("Equipe Dois", "TDO", "BRA", "Recife", Color.RED, Color.BLACK, 250000, 2027)
	GameManager.world = w2
	for i in 3:
		Career.advance_week(w2, true)
	UIManager.goto("hub")
	UIManager.push("talentos", {"view": "olheiros"})
	await _shot("07-sem-olheiro", UIManager.current())
	# Presidente.
	var p := Org.new_career("Liga Teste", "LT", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], 2027)
	GameManager.world = p
	ScoutNetwork.toggle_focus(p, "CONMEBOL")
	for i in 8:
		Career.advance_week(p, true)
	UIManager.goto("hub")
	UIManager.push("talentos", {"view": "olheiros"})
	page = UIManager.current()
	await _shot("08-presidente", page)
	var pf: Array = scout_desk.live_finds(p)
	_check(not pf.is_empty(), "indicações do presidente")
	if not pf.is_empty():
		page._open(int(pf[0].id))
		await _shot("09-presidente-relatorio", UIManager.current())
	print("Olheiros (tela) • %d verificações • %d falhas" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)
