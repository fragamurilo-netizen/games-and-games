extends Node
## Prova de cartazes (temporário).
var out_dir := "user://shots"
var prefix := ""

func _ready() -> void:
	_run()

func _run() -> void:
	AppSettings.intro = false
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	RenderingServer.render_loop_enabled = false
	for i in 10: await get_tree().process_frame
	await UIManager.screens_ready()
	GameManager.use_slot(1, false)
	await GameManager.load_save_async()
	var w := GameManager.world
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color("#0A0A0B")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var seen := {}
	var list := []
	var evs: Array = w.events.values()
	evs.sort_custom(func(x: FightEvent, y: FightEvent) -> bool: return x.week < y.week)
	for ev: FightEvent in evs:
		var look := OrgLook.of_event(w, ev)
		var key := String(look.get("name", "")) + String(look.get("key", ""))
		if seen.has(key): continue
		for b: Bout in Card.bouts(w, ev):
			if b.main_event and w.fighter(b.a) != null and w.fighter(b.b) != null:
				seen[key] = true
				list.append([b, ev])
				break
	var mine := Career.pending_user_bouts(w)
	if not mine.is_empty():
		list.push_front([mine[0], w.event((mine[0] as Bout).event_id)])
	print("ligas: ", list.size())
	var mode := "hero"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--modo="): mode = a.substr(7)
	var vp := get_viewport().get_visible_rect().size
	var cell := Vector2(556, 520) if mode in ["hero", "atleta"] else (Vector2(1000, 470) if mode == "wide" else Vector2(190, 250))
	var cols := maxi(1, int((vp.x - 10) / (cell.x + 14)))
	var rows := maxi(1, int((vp.y - 10) / (cell.y + 14)))
	var skip := 0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--pular="): skip = int(a.substr(8))
	list = list.slice(skip)
	if mode == "atleta":
		var crew := w.user_fighters()
		var champs: Array = w.champions.values().map(func(id: Variant) -> Fighter: return w.fighter(int(id))).filter(func(f: Variant) -> bool: return f != null)
		var some: Array = crew.slice(0, 2) + champs.slice(0, 2) + w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id != w.user_team_id and not Promotions.on_roster(w, f)).slice(40, 44)
		for i in some.size() + 1:
			var p := AthletePoster.of_team(w, w.user_team(), crew) if i == 0 else AthletePoster.of_athlete(w, some[i - 1])
			p.position = Vector2(10 + (i % cols) * (cell.x + 14), 10 + (i / cols) * (cell.y + 14))
			p.size = cell
			layer.add_child(p)
		list.clear()
	for i in mini(list.size(), cols * rows):
		var p := FightPoster.of_bout(w, list[i][0], list[i][1], mode == "mini")
		p.position = Vector2(10 + (i % cols) * (cell.x + 14), 10 + (i / cols) * (cell.y + 14))
		p.size = cell
		layer.add_child(p)
	for i in 30: await get_tree().process_frame
	# Retrato novo é fotografado num SubViewport: precisa do desenho ligado.
	RenderingServer.render_loop_enabled = Portraits.pending() > 0
	var guard := 0
	while Portraits.pending() > 0 and guard < 1500:
		await get_tree().process_frame
		guard += 1
	RenderingServer.render_loop_enabled = false
	for i in 90: await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in 5: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%scartaz_%s_%d.png" % [out_dir, prefix, mode, skip])
	print("[foto] ok")
	get_tree().quit()
