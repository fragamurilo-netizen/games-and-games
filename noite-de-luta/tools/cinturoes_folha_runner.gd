extends Node
## Folha de cinturões: o de cada organização nas duas edições, com o nome embaixo.
## xvfb-run -a -s "-screen 0 1700x1100x24" godot --audio-driver Dummy --path . --resolution 1560x1000
##   --script res://tools/design_shots.gd -- --runner=cinturoes_folha_runner --out=DIR [--loja | --pessoal] [--px=360] [--de=0] [--ate=12]

var out_dir := "/tmp/cinturoes"


class Sheet:
	extends Control
	var items: Array = []

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#17181C"))
		for it: Array in items:
			var r: Rect2 = it[0]
			BeltArt.draw_belt(self, r, it[1], it.size() > 3 and it[3])
			draw_string(Fonts.ui(600, 90), r.position + Vector2(0, r.size.y + 15), it[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.75))


func _ready() -> void:
	_run()


func _run() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var args := OS.get_cmdline_user_args()
	var px := 200.0
	var from := 0
	var to := 99
	for a in args:
		if a.begins_with("--px="):
			px = float(a.substr(5))
		if a.begins_with("--de="):
			from = int(a.substr(5))
		if a.begins_with("--ate="):
			to = int(a.substr(6))
	for mirror: bool in [false, true]:
		if (mirror and "--pessoal" in args) or (not mirror and "--loja" in args):
			continue
		RealWorld.activate(true, mirror)
		var s := Sheet.new()
		s.size = Vector2(get_window().size)
		add_child(s)
		var x := 20.0
		var y := 16.0
		var n := 0
		for nm: String in RealOrgs.doc().orgs:
			n += 1
			if n <= from or n > to:
				continue
			var shown := MirrorBrands.name_of(nm) if mirror else nm
			var lk := OrgLook.of(Promotions.ident_of_name(null, shown + " 1"))
			s.items.append([Rect2(x, y, px, px * .36), lk, shown])
			x += px + 20.0
			if x > s.size.x - px:
				x = 20.0
				y += px * .36 + 40.0
		# Espera o estúdio fotografar todos.
		for i in 900:
			await get_tree().process_frame
			if i > 4 and BeltStudio._queue.is_empty() and BeltStudio._me != null and BeltStudio._me._job.is_empty():
				break
			s.queue_redraw()
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/folha-%s%s.png" % [out_dir, "loja" if mirror else "pessoal", "" if from == 0 else "-%d" % from])
		s.queue_free()
	get_tree().quit()
