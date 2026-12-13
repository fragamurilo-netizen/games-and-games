extends SceneTree
## Elenco da transmissão em tamanho de inspeção. Para conferir a roupa nos dois perfis.
## godot --path . --resolution 1500x770 --script res://tools/arena_cast_sheet.gd -- --out=/tmp/equipe.png

class Sheet extends Control:
	var actors: Array = []

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#191E28"))
		draw_rect(Rect2(0, size.y * 0.81, size.x, size.y * 0.19), Color("#ACAAA6"))
		var unit := size.y / 9.7
		for i in actors.size():
			var g: Rig2D = actors[i]
			var x := size.x * (float(i) + 0.5) / float(actors.size())
			g.draw(self, x - unit * g.dir * 0.16, size.y * 0.91, unit)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var out := "/tmp/equipe.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var sheet := Sheet.new()
	sheet.size = root.get_visible_rect().size
	if "--fichas" in OS.get_cmdline_user_args():
		root.add_child(sheet)
		var portraits := root.get_node("Portraits")
		var kit := load("res://scripts/ui/fight_kit.gd") as GDScript
		var roles := ["striking", "fisio", "fisico", "nutri", "olheiro"]
		var width := sheet.size.x / roles.size()
		var px := int(minf(sheet.size.y, width) * 0.94)
		for j in roles.size():
			var sd := {"face":442+j, "age":37+3*j, "role":roles[j], "eth":j+1, "fem":j in [0, 3]}
			var portrait: Control = kit.staff_portrait(sd, px, Color("#244E97"))
			portrait.position = Vector2(width * j + (width - px) * 0.5, (sheet.size.y - px) * 0.5)
			portrait.size = Vector2(px, px)
			sheet.add_child(portrait)
		await process_frame
		while portraits.pending() > 0:
			await process_frame
		await _save(out)
		return
	var w := GameWorld.new()
	w.rng.seed = 8
	var fa := FighterGenerator.make(w, "M77", 70.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, "M77", 70.0, 0, false, "USA")
	var stage: Control = load("res://scripts/ui/fight2d/fight_stage_2d.gd").new()
	stage.setup(w, fa, fb)
	stage.apply_identity({"key":"ufc", "logo":"UFC", "c1":Color("#BE272F"), "c2":Color.WHITE})
	sheet.actors = [stage.ref, stage.doctor, stage.coaches[0], stage.announcer, stage._promoter()]
	for i in sheet.actors.size():
		var actor: Rig2D = sheet.actors[i]
		actor.px = 0.0
		actor.dir = 1.0 if i % 2 == 0 else -1.0
		actor.pose = stage._relaxed(actor)
		actor.pose.merge({"na_s":-11.0, "na_e":21.0, "fa_s":24.0, "fa_e":26.0, "tw":-18.0}, true)
		actor.reset_feet()
	stage.free()
	root.add_child(sheet)
	await _save(out)


func _save(out: String) -> void:
	await process_frame
	await process_frame
	var err := root.get_texture().get_image().save_png(out)
	print(out, " ", error_string(err))
	quit(0 if err == OK else 1)
