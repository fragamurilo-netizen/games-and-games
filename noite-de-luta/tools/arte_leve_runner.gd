extends Node
## Quanto cada tipo de arte custa ao abrir a página do evento e o cartaz (4.21.2).
## --script res://tools/design_shots.gd -- --runner=arte_leve_runner --out=DIR
const Poster := preload("res://scripts/ui/night_art/night_poster.gd")
const Figure := preload("res://scripts/ui/night_art/night_figure.gd")
var out_dir := "user://arte"
var fails := 0


func _ready() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color("#D20A0A"), Color("#F1F0EC"), Org.START_FUNDS[1], 2027, "Las Vegas", "", true)
	w.delegate_cards = true
	Tutorial.skip(w)
	GameManager.start_career(w)
	Career.advance_week(w, true)
	var evs := Org.upcoming_events(w).filter(func(e: FightEvent) -> bool: return Org.event_bouts(w, e).size() > 2)
	var was := AppSettings.poster_art
	var cost := {}
	for mode: String in ["leve", "3d", "sem"]:
		AppSettings.poster_art = mode
		Figure._shots.clear()
		# O cartaz do modo anterior ainda está saindo da tela.
		for i in 60:
			await get_tree().process_frame
		var ev: FightEvent = evs[0]
		var worst := 0.0
		var total := 0.0
		UIManager.push("event", {"id": ev.id})
		var last := Time.get_ticks_usec()
		var bodies := 0
		for i in 90:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - last) / 1000.0)
			total += maxf(0.0, (now - last) / 1000.0 - 17.0)
			last = now
			bodies = maxi(bodies, get_tree().root.find_children("NightFigure*", "", true, false).size())
		cost[mode] = total
		print("%s: pior quadro %.0f ms, travado %.0f ms, bonecos %d" % [mode, worst, total, bodies])
		if (bodies > 0) != (mode == "3d"):
			push_error("Boneco 3D no modo errado: " + mode)
			fails += 1
		await _shot("evento-" + mode)
		UIManager.back()
		await get_tree().process_frame
		Poster.open(w, evs[mini(1, evs.size() - 1)])
		await _shot("cartaz-" + mode)
		UIManager.close_modal()
		await get_tree().process_frame
	AppSettings.poster_art = was
	print("FALHAS ", fails)
	get_tree().quit(int(fails > 0))


func _shot(tag: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in 500:
		await get_tree().process_frame
		if i > 40 and Portraits.pending() == 0 and not Figure.pending():
			break
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(tag + ".png"))
