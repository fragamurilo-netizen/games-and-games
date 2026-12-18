extends Node
## Capturas da 3.13.0 (competições reais): o diretório com os logos oficiais, a página de cada
## casa no estilo do site dela (capa, menu, regras e estrutura) e a transmissão de cada uma (placar,
## lona e faixa) numa carreira do Mundo real.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --audio-driver Dummy --path . --resolution 390x844
##   --script res://tools/design_shots.gd -- --runner=competicoes_reais_runner --out=DIR [--only=paginas|tv]

var out_dir := "user://shots"
var prefix := ""
var w: GameWorld


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	var _pw := 0
	while Portraits.pending() > 0 and _pw < 1500:
		await get_tree().process_frame
		_pw += 1
	await _frames(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _scroll_to(start: String, above: int = 60) -> void:
	var s: BaseScreen = UIManager.current()
	var sc := s.scroll()
	for n in sc.find_children("*", "Label", true, false):
		var l := n as Label
		if l.text.to_lower().begins_with(start.to_lower()) and l.is_visible_in_tree():
			sc.scroll_vertical = maxi(0, int(l.global_position.y - sc.global_position.y + sc.scroll_vertical) - above)
			break
	await _frames(4)


func _run() -> void:
	var only := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	RealWorld.pending = true
	w = Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	GameManager.start_career(w)
	for i in 6:
		Career.advance_week(w, true)
	await _frames(4)
	if only in ["", "paginas"]:
		await _pages()
	if only in ["", "tv"]:
		await _tv()
	GameManager.delete_save()
	get_tree().quit()


func _pages() -> void:
	UIManager.goto("hub")
	UIManager.push("competicao")
	await _shot("01-organizacoes")
	await _scroll_to("Promoções", 20)
	await _shot("01b-organizacoes-promocoes")
	await _scroll_to("Promoções históricas", 20)
	await _shot("01c-organizacoes-historicas")
	var pages := [["Cage Warriors", ["eventos", "campeoes", "sobre"]], ["KSW", ["eventos", "regras"]], ["RIZIN", ["eventos", "regras"]],
		["ONE Championship", ["eventos", "regras"]], ["Oktagon MMA", ["eventos"]], ["LFA", ["eventos"]], ["Jungle Fight", ["eventos", "sobre"]],
		["Superior Challenge", ["regras"]], ["Professional Fighters League", ["eventos", "sobre"]], ["Brave CF", ["eventos"]], ["ACA", ["eventos"]],
		["SFT", ["eventos", "regras"]], ["Fight Nights", ["regras"]], ["TKO MMA", ["eventos", "sobre"]]]
	for it: Array in pages:
		var series := String(it[0])
		for tab: String in it[1]:
			UIManager.push("competicao", {"series": series, "tab": tab})
			await _frames(6)
			await _shot("02-%s-%s" % [series.to_lower().replace(" ", "-"), tab])
			UIManager.back()
			await _frames(3)


func _tv() -> void:
	UIManager.goto("hub")
	await _frames(4)
	var fa: Fighter = null
	var fb: Fighter = null
	for f: Fighter in w.fighters.values():
		if f.division == "M70" and not f.retired and f.is_pro():
			if fa == null:
				fa = f
			elif fb == null:
				fb = f
				break
	# [captura, tier, nação, nome, cidade]
	var evs := [["cw", 1, "ENG", "Cage Warriors 220", "London"], ["ksw", 0, "POL", "KSW 125", "Warszawa"], ["rizin", 0, "JPN", "RIZIN 55", "Tokyo"],
		["lfa", 1, "USA", "LFA 249", "Houston"], ["oktagon", 0, "CZE", "Oktagon MMA 101", "Praha"], ["jungle", 1, "BRA", "Jungle Fight 160", "Rio de Janeiro"]]
	# Fundo preto por cima do jogo e o palco no tamanho da tela de luta (base 600 × 1066).
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.position = Vector2.ZERO
	bg.size = Vector2(600, 1066)
	get_tree().root.add_child(bg)
	for o: Array in evs:
		var stage := FightStage2D.new()
		stage.setup(w, fa, fb)
		stage.position = Vector2(0, 213)
		stage.size = Vector2(600, 640)
		stage.theme = load("res://assets/theme/main_theme.tres")
		get_tree().root.add_child(stage)
		stage.set_process(false)
		var ev := FightEvent.new()
		ev.name = String(o[3])
		ev.tier = int(o[1])
		ev.nation = String(o[2])
		ev.city = String(o[4])
		stage.set_event(w, ev)
		stage.set_scorebug({"a": fa.last.to_upper(), "b": fb.last.to_upper(), "ta": "4", "tb": "9", "title": "", "rounds": 3})
		stage.bout_info = {"event": RealOrgs.event_title(RealOrgs.of(Promotions.ident_of_name(w, ev.name)), ev.name, ev.city), "slot": "Luta principal", "div": "Peso-leve", "rounds": 3, "title": false}
		for _i in 30:
			stage._process(1.0 / 60.0)
		stage.set_clock(2, "3:42")
		stage.queue_redraw()
		await _frames(3)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s03-tv-%s.png" % [out_dir, prefix, String(o[0])])
		print("[tv] ", o[0])
		stage.queue_free()
		await _frames(3)
	bg.queue_free()
