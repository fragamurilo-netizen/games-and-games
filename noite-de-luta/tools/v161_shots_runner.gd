extends Node
## Capturas da 1.62.0: cartaz de cada organização (textura, destaque, canal, contagem regressiva,
## cinturão), tela de cinturões, diretório e página de cada competição e golpes por alvo na ficha.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844
## --script res://tools/design_shots.gd -- --runner=v161_shots_runner --out=DIR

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
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(10)
	var w := Career.new_career("Matilha Fight Team", "", "BRA", "Curitiba", Color("#1D3557"), Color("#F1F0EC"), 900000.0, 2027)
	GameManager.start_career(w)
	for i in 30:
		Career.advance_week(w, true)
	UIManager.goto("hub")
	await _frames(6)
	var evs: Array = w.events.values()
	evs.sort_custom(func(a: FightEvent, b: FightEvent) -> bool: return a.week < b.week)
	var seen := {}
	var reg_series := ""
	var cont_series := ""
	for ev: FightEvent in evs:
		if ev.week < w.week or ev.done or Card.bouts(w, ev).is_empty():
			continue
		var k := Promotions.org_key(w, ev)
		var bucket := "reg" if k == "reg" else ("ufc" if k == "ufc" else ("cont" if OrgEmblems.has(k) and k != "dwcs" else ""))
		if bucket == "" or int(seen.get(bucket, 0)) >= (2 if bucket != "ufc" else 1):
			continue
		seen[bucket] = int(seen.get(bucket, 0)) + 1
		var series := ev.name.rstrip("0123456789 ").strip_edges()
		if bucket == "reg" and reg_series == "" and (DataDB.mma()["promo_marks"] as Dictionary).has(series):
			reg_series = series
		if bucket == "cont" and cont_series == "":
			cont_series = series
		UIManager.push("event", {"id": ev.id})
		await _frames(6)
		await _shot("01-cartaz-%s" % series.to_lower().replace(" ", "-"))
		UIManager.back()
		await _frames(4)
	UIManager.push("titles")
	await _frames(8)
	await _shot("02-cinturoes")
	await _scroll_to("Cinturões continentais", 120)
	await _shot("02b-cinturoes-continentais")
	UIManager.back()
	await _frames(4)
	UIManager.push("competicao")
	await _frames(8)
	await _shot("03-organizacoes")
	await _scroll_to("Promoções", 20)
	await _shot("03b-organizacoes-promocoes")
	UIManager.back()
	await _frames(4)
	for s: String in [reg_series, cont_series, "Contender Series", Promotions.top_short()]:
		if s == "":
			continue
		UIManager.push("competicao", {"series": s})
		await _frames(8)
		await _shot("04-org-%s" % s.to_lower().replace(" ", "-"))
		var sc := UIManager.current().scroll()
		sc.scroll_vertical = 640
		await _frames(4)
		await _shot("04b-org-%s" % s.to_lower().replace(" ", "-"))
		UIManager.back()
		await _frames(4)
	var best: Fighter = null
	for f: Fighter in w.fighters.values():
		if f.is_pro() and not f.retired and Promotions.on_roster(w, f) and (best == null or f.popularity > best.popularity):
			best = f
	if best != null:
		UIManager.push("fighter", {"id": best.id, "tab": "carreira"})
		await _frames(8)
		await _scroll_to("Golpes certos por alvo", 220)
		await _shot("05-ficha-alvos")
		UIManager.back()
	GameManager.delete_save()
	get_tree().quit()
