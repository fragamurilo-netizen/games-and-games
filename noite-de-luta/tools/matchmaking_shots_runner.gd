extends Node
## Capturas do matchmaker do presidente (3.20.0): Ideias de luta (todas e uma categoria), Por
## categoria com o momento de cada um, adversários pela nota de casamento, a dupla no cartaz com as
## condições, e o card completado pelo "Completar".
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=matchmaking_shots_runner --out=DIR

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	var _pw := 0
	while Portraits.pending() > 0 and _pw < 1200:
		await get_tree().process_frame
		_pw += 1
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _scroll(px: int) -> void:
	var sc := _find_scroll(UIManager.current())
	if sc != null:
		sc.scroll_vertical = px
	await _frames(3)


func _find_scroll(n: Node) -> ScrollContainer:
	if n is ScrollContainer and (n as ScrollContainer).vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		return n
	for ch in n.get_children():
		var r := _find_scroll(ch)
		if r != null:
			return r
	return null


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Org.new_career("Liga Global de Combate", "LGC", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], 2027)
	GameManager.start_career(w)
	UIManager.goto("hub")
	await _frames(4)
	var ev: FightEvent = null
	for e: FightEvent in Org.upcoming_events(w):
		if e.week - w.week >= 4 and Org.event_bouts(w, e).size() < e.slots:
			ev = e
			break
	if ev == null:
		print("sem noite aberta")
		get_tree().quit()
		return
	# Abre espaço no card: fica só a luta principal (o resto o presidente casa).
	for b: Bout in Org.event_bouts(w, ev):
		if not b.main_event and not b.title:
			Career.cancel_bout(w, b, "captura")
	UIManager.push("org_event", {"id": ev.id})
	await _shot("m01_card_aberto")
	UIManager.push("book", {"event": ev.id})
	await _shot("m02_ideias")
	await _scroll(700)
	await _shot("m03_ideias_mais")
	var bk := UIManager.current()
	var best := MatchIdeas.board(w, ev, 1)
	bk.set("_idiv", "M77")
	bk.refresh()
	await _scroll(0)
	await _shot("m04_ideias_meio_medio")
	if not best.is_empty():
		bk.call("propose", best[0]["a"], best[0]["b"])
		await _scroll(0)
		await _shot("m05_oferta")
	bk.set("_mode", "categoria")
	bk.set("_a", -1)
	bk.set("_b", -1)
	bk.set("_div", "M66")
	bk.refresh()
	await _scroll(0)
	await _shot("m06_por_categoria")
	var champ := w.fighter(int(w.champions.get("M66", -1)))
	var pick: Fighter = champ if champ != null and MatchIdeas.free_for(w, ev, champ) else null
	if pick == null:
		for f: Fighter in Org.roster(w, "M66"):
			if MatchIdeas.free_for(w, ev, f):
				pick = f
				break
	if pick != null:
		bk.set("_a", pick.id)
		bk.set("_b", -1)
		bk.refresh()
		await _scroll(0)
		await _shot("m07_adversarios")
	UIManager.back()
	var n := Org.auto_fill(w, ev)
	print("completou ", n)
	UIManager.current().refresh()
	await _shot("m08_card_completo")
	await _scroll(100000)
	await _shot("m09_card_completo_lutas")
	get_tree().quit()
