extends Node
## Capturas da 1.54 (parte 2): as marcas das promoções do mundo nas noites regionais e no histórico
## da ficha do lutador, e as telas do UFC (noite, cartaz, rankings, cinturões).
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844
## --script res://tools/design_shots.gd -- --runner=v154b_shots_runner --out=DIR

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
	for i in 20:
		Career.advance_week(w, true)
	UIManager.goto("hub")
	await _frames(6)
	# Noites: duas promoções nacionais e uma série de nome genérico, e uma do UFC com card.
	var nat := 0
	var gen := 0
	var ufc_done := false
	var evs: Array = w.events.values()
	evs.sort_custom(func(a: FightEvent, b: FightEvent) -> bool: return a.week < b.week)
	for ev: FightEvent in evs:
		var k := Promotions.org_key(w, ev)
		if k == "reg":
			var series := Promotions._series(ev)
			var is_nat := (DataDB.mma()["promo_marks"] as Dictionary).has(series)
			if (is_nat and nat < 2) or (not is_nat and gen < 1):
				if is_nat:
					nat += 1
				else:
					gen += 1
				UIManager.push("event", {"id": ev.id})
				await _frames(6)
				await _shot("10-noite-%s" % series.to_lower().replace(" ", "-"))
				UIManager.back()
				await _frames(4)
		elif k == "ufc" and not ufc_done and ev.week >= w.week and not ev.bouts.is_empty():
			ufc_done = true
			UIManager.push("event", {"id": ev.id})
			await _frames(6)
			await _shot("11-noite-ufc")
			UIManager.back()
			await _frames(4)
	# Ficha de um lutador veterano com histórico regional.
	var best: Fighter = null
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro():
			continue
		var regs := 0
		for h: Dictionary in f.history + PastFights.of(w, f):
			var e := String(h.get("event", ""))
			if not e.begins_with("UFC"):
				regs += 1
		if regs >= 4 and (best == null or f.popularity > best.popularity) and Rankings.p4p_rank(w, f) > 0:
			best = f
	if best != null:
		UIManager.push("fighter", {"id": best.id})
		await _frames(8)
		await _shot("12-ficha-topo")
		UIManager.back()
		await _frames(4)
		UIManager.push("fighter", {"id": best.id, "tab": "carreira"})
		await _frames(8)
		await _scroll_to("Lutas", 10)
		await _shot("13-ficha-historico")
		UIManager.back()
		await _frames(4)
	# Um lutador de fora do UFC, com as últimas lutas nas promoções do país dele.
	var reg: Fighter = null
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro() or f.history.size() < 2 or Promotions.on_roster(w, f):
			continue
		var last := String((f.history.back() as Dictionary).get("event", ""))
		var series := last.rstrip("0123456789 ").strip_edges()
		if (DataDB.mma()["promo_marks"] as Dictionary).has(series) and (reg == null or f.history.size() > reg.history.size()):
			reg = f
	if reg != null:
		UIManager.push("fighter", {"id": reg.id, "tab": "carreira"})
		await _frames(8)
		await _scroll_to("Lutas", 10)
		await _shot("13b-ficha-historico-regional")
		UIManager.back()
		await _frames(4)
	UIManager.push("rankings", {"div": "p4p"})
	await _frames(6)
	await _shot("14-rankings-peso-por-peso")
	UIManager.back()
	await _frames(4)
	# Uma Fight Night do UFC em Las Vegas (UFC APEX).
	for ev: FightEvent in evs:
		if Promotions.venue(w, ev) != "":
			UIManager.push("event", {"id": ev.id})
			await _frames(6)
			await _shot("15-noite-ufc-apex")
			UIManager.back()
			await _frames(4)
			break
	GameManager.delete_save()
	get_tree().quit()
