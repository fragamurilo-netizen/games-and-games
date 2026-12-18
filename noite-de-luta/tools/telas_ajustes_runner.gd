extends Node
## Capturas das telas do pedido de 18/12 (Eduardo): presidente do UFC no Mundo real, no modo claro.
## Início com a noite de hoje, a noite com resultados, a ficha de um lutador (topo e "Como luta").

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(8)
	var _pw := 0
	while Portraits.pending() > 0 and _pw < 1200:
		await get_tree().process_frame
		_pw += 1
	await _frames(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _find_label(n: Node, txt: String) -> Control:
	if n is Label and (n as Label).text.to_lower() == txt.to_lower() and (n as Control).is_visible_in_tree():
		return n
	for c in n.get_children():
		var r := _find_label(c, txt)
		if r != null:
			return r
	return null


func _scroll_to(txt: String, extra := 0) -> void:
	var s: BaseScreen = UIManager.current()
	await _frames(4)
	var lb := _find_label(s, txt)
	if lb == null:
		print("[aviso] sem rótulo ", txt)
		return
	var sc := s.scroll()
	sc.scroll_vertical = int(lb.global_position.y - sc.global_position.y + sc.scroll_vertical - 40 + extra)


func _run() -> void:
	AppSettings.appearance = "claro"
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLUE, 20000000, 8, "Las Vegas", "", true)
	GameManager.start_career(w)
	# Avança até a semana de uma noite, fechando as outras sem tela.
	var guard := 0
	while Org.night_this_week(w) == null and guard < 20:
		guard += 1
		GameManager.advance_week()
	var ev := Org.night_this_week(w)
	for inc: Dictionary in FightWeek.pending(w, ev):
		if String(inc["kind"]) == "lesao":
			FightWeek.cancel_injury(w, inc, true)
		else:
			FightWeek.cancel_weight(w, inc)
	UIManager.goto("hub")
	await _shot("01_inicio")
	UIManager.push("org_event", {"id": ev.id})
	await _shot("02_card_do_evento")
	UIManager.push("night", {"id": ev.id})
	await _shot("03_noite_antes")
	var lst := Org.event_bouts(w, ev)
	for b: Bout in lst:
		Career.simulate(w, b)
	UIManager.current().refresh()
	await _shot("04_noite_resultados")
	UIManager.current().scroll().scroll_vertical = 900
	await _shot("05_noite_resultados_meio")
	UIManager.current().scroll().scroll_vertical = 100000
	await _shot("06_noite_resultados_fim")
	UIManager.back()
	await _frames(4)
	UIManager.current().refresh()
	await _shot("07_card_do_evento_depois")
	var main_b: Bout = lst.back()
	var champ := w.fighter(main_b.a)
	var heavy: Array = w.rankings.get("M120", [])
	var hw := w.fighter(int(heavy[2])) if heavy.size() > 2 else champ
	UIManager.push("fighter", {"id": hw.id})
	await _shot("08_ficha_topo")
	await _scroll_to("Como luta")
	await _shot("09_ficha_como_luta")
	# Um veterano aposentado (como o José Aldo do print).
	var old: Fighter = null
	for f: Fighter in w.fighters.values():
		if f.retired and String(f.display_name()).contains("Aldo"):
			old = f
			break
	if old != null:
		UIManager.push("fighter", {"id": old.id})
		await _shot("10_ficha_aldo")
		await _scroll_to("Como luta")
		await _shot("11_aldo_como_luta")
		var fs := UIManager.current()
		fs.set("_attrs_open", true)
		fs.refresh()
		await _frames(10)
		fs.set("_attrs_open", false)
		fs.refresh()
		await _scroll_to("Como luta")
		await _shot("12_aldo_como_luta_depois_de_abrir")
		fs.set("_tab", "carreira")
		fs.refresh()
		await _frames(10)
		fs.set("_tab", "ficha")
		fs.refresh()
		await _scroll_to("Como luta")
		await _shot("13_aldo_como_luta_depois_de_aba")
		UIManager.back()
		await _frames(6)
		UIManager.switch_area("titles")
		await _frames(6)
		UIManager.push("fighter", {"id": old.id})
		await _frames(30)
		await _scroll_to("Como luta")
		await _shot("14_aldo_pelos_cinturoes")
	print("[fim]")
	get_tree().quit()
