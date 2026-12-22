extends Node
## Folha de contato das telas dos funcionários (--out=PASTA --empresa=agencia --min=8).
## Conferência visual de scripts/computer/leisure_screens.gd; não faz parte do jogo.

const Doc := preload("res://scripts/computer/live_document.gd")


func _arg(key: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return a.get_slice("=", 1)
	return fallback


func _ready() -> void:
	var sim := OfficeSim.new()
	sim.setup(_arg("empresa", "agencia"), "m", 4242)
	for i in 700:
		sim.tick(0.2)
	var out := _arg("out", "user://")
	var minutes := float(_arg("min", "8"))
	var ids: Array = sim.pcs.data.apps.keys()
	ids.append("virus")
	var workers: Array = sim.staff.filter(func(e: Employee) -> bool: return not e.gone())
	var page := 0
	while page * 9 < ids.size():
		var view := SubViewport.new()
		view.size = Vector2i(3 * 832 + 40, 3 * 468 + 40)
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		view.disable_3d = true
		add_child(view)
		for i in 9:
			var k := page * 9 + i
			if k >= ids.size():
				break
			var e: Employee = workers[k % workers.size()]
			sim.pcs.ills.erase(e.id)
			if ids[k] == "virus":
				sim.pcs.ills[e.id] = {"since": sim.abs_min - minutes, "until": INF, "called": true}
			else:
				sim.pcs.open(e, ids[k], 60.0)
				sim.pcs.use[e.id].since = sim.abs_min - minutes
			var row := sim.pcs.frame(e)
			row.mode = Doc.View.WEB
			var doc := Doc.new()
			doc.size = Doc.SIZE
			doc.position = Vector2(10 + (i % 3) * 842, 10 + (i / 3) * 478)
			doc.clip_contents = true
			view.add_child(doc)
			doc.refresh(row, sim.pcs.data, "10:30")
		for f in 4:
			await get_tree().process_frame
		view.get_texture().get_image().save_png("%s/telas_%d.png" % [out, page])
		page += 1
	get_tree().quit()
