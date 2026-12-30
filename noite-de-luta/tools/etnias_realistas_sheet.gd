extends SceneTree
## Retratos realistas gerados, uma fileira por país, pelo mesmo caminho do jogo. Confere se cada
## população lê como gente de lá. Imprime a origem do rosto doador contra a etnia do atleta.
## godot --path . --resolution 1300x1400 --script res://tools/etnias_realistas_sheet.gd -- --out=X.png [--nations=NGA,JPN] [--n=8] [--cell=150] [--fem] [--seed=77] [--so-numeros]
const Studio := preload("res://scripts/generation/studio_portrait.gd")
const KEYS := ["nor", "eur", "med", "arb", "lat", "and", "mix", "afr", "eas", "sas", "hae", "pac", "sea", "slv", "bal", "cel", "cau", "naf", "cas", "nil", "mel", "sah"]


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var out := ""
	var nations := "NGA,ETH,BRA,MEX,PER,JPN,CHN,THA,PHI,IND,IRN,MAR,GEO,RUS,KAZ,SWE,IRL,NZL".split(",")
	var n := 8
	var cell := 150
	var fem := false
	var seed_v := 77
	var dry := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--nations="): nations = a.substr(10).split(",")
		elif a.begins_with("--n="): n = int(a.substr(4))
		elif a.begins_with("--cell="): cell = int(a.substr(7))
		elif a.begins_with("--seed="): seed_v = int(a.substr(7))
		elif a == "--fem": fem = true
		elif a == "--so-numeros": dry = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var sheet := Image.create(n * cell, nations.size() * cell, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#5A5E66"))
	var spec_of: Callable = load("res://scripts/autoload/portraits.gd").spec_of
	for row in nations.size():
		var line := ""
		var near_sum := 0.0
		var gap_sum := 0.0
		for k in n:
			var f := FighterGenerator.make(w, "F57" if fem else ["M61", "M70", "M77", "M93"][k % 4], 68.0, 22 + (k * 3) % 14, false, nations[row])
			var job: Dictionary = Studio.recipe(spec_of.call(w, f))
			if job.is_empty():
				line += " (vazio)"
				continue
			var face: Dictionary = job.get("face", {})
			var parts: Vector4i = job.get("parts", Vector4i(-1, -1, -1, -1))
			if parts.x >= 0:
				var e := int(face.get("eth", f.eth))
				var kin: Dictionary = Studio.KIN[clampi(e, 0, Studio.KIN.size() - 1)]
				var worst := 1.0
				for id: int in [parts.x, parts.y, parts.z, parts.w]:
					var near := 0.0
					for g: String in kin:
						near = maxf(near, float(kin[g]) * float(Studio.Bank.people[id].origem.get(g, 0.0)))
					worst = minf(worst, near)
				near_sum += worst / n
				line += " %s:%.2f" % [KEYS[e], worst]
			if dry:
				continue
			job["ink_mask"] = Studio.ink_for(job)
			job["mesh"] = Studio.mesh_of(job)
			var vp := SubViewport.new()
			vp.size = Vector2i(cell, cell)
			vp.transparent_bg = true
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			root.add_child(vp)
			vp.add_child(Studio.draw_at(cell, job, Studio.load_pages(f.is_female(), job, cell)))
			await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			sheet.blend_rect(img, Rect2i(0, 0, cell, cell), Vector2i(k * cell, row * cell))
			vp.queue_free()
		print("%s pior parentesco médio %.2f |%s" % [nations[row], near_sum, line])
	if not dry:
		sheet.save_png(out)
	quit()
