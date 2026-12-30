extends Node
## Galeria da geração de rostos: atletas fictícios criados como na carreira, sem escolher a dedo.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --audio-driver Dummy --path . --script res://tools/design_shots.gd -- \
##   --runner=facegen_galeria_runner --out=/tmp/fg --n=24 --cols=6 --cell=320 [--fem] [--seed=1] [--idade=NN] [--cara=riso,raiva] [--nac=BRA,RUS]

const Studio := preload("res://scripts/generation/studio_portrait.gd")
var out_dir := "/tmp/fg"


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _ready() -> void:
	out_dir = _arg("out", out_dir)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var n := int(_arg("n", "24"))
	var cols := int(_arg("cols", "6"))
	var cell := int(_arg("cell", "320"))
	var fem := "--fem" in OS.get_cmdline_user_args()
	var age := int(_arg("idade", "0"))
	var nations: Array = Array(_arg("nac", "").split(",", false))
	var name_ := _arg("nome", "galeria-f" if fem else "galeria-m")
	var w := GameWorld.new()
	w.rng.seed = int(_arg("seed", "1"))
	seed(int(_arg("seed", "1")))
	var divs := ["F52", "F57", "F61", "F66"] if fem else ["M57", "M61", "M66", "M70", "M77", "M84", "M93", "M120"]
	const NATS := ["BRA", "USA", "RUS", "NGA", "JPN", "MEX", "GBR", "IRL", "FRA", "CHN", "KAZ", "GEO", "CMR", "AUS", "NZL", "POL", "PER", "IND", "KOR", "SWE", "ARG", "TUR", "MAR", "RSA"]
	var vp := SubViewport.new()
	var rows := ceili(float(n) / cols)
	vp.size = Vector2i(cols * cell, rows * cell)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("2a2c31")
	bg.size = vp.size
	vp.add_child(bg)
	var t0 := Time.get_ticks_msec()
	for i in n:
		var nat: String = nations[i % nations.size()] if not nations.is_empty() else NATS[i % NATS.size()]
		if "--mesmo" in OS.get_cmdline_user_args():
			w.rng.seed = int(_arg("seed", "1"))
			seed(int(_arg("seed", "1")))
			nat = nations[0] if not nations.is_empty() else NATS[0]
		var f := FighterGenerator.make(w, divs[(0 if "--mesmo" in OS.get_cmdline_user_args() else i) % divs.size()], w.rng.randf_range(58.0, 80.0), 0, false, nat)
		var spec := Portraits.spec_of(w, f)
		if age > 0:
			spec.age = age
		if _arg("cara", "") != "":
			var faces := _arg("cara", "").split(",")
			spec["express"] = {faces[i % faces.size()]: float(_arg("forca", "1"))}
		var recipe := Studio.recipe(spec)
		recipe["ink_mask"] = Studio.ink_for(recipe)
		if "--ver" in OS.get_cmdline_user_args():
			_report(i, recipe)
		var view := Studio.draw_at(cell, recipe, Studio.load_pages(fem, recipe, cell))
		view.position = Vector2(i % cols, i / cols) * cell
		vp.add_child(view)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out_dir.path_join(name_ + ".png"))
	print("%s: %d rostos em %d ms" % [name_, n, Time.get_ticks_msec() - t0])
	get_tree().quit()


## Triângulos virados na malha de uma receita: cada um é uma dobra visível no rosto.
func _report(n: int, recipe: Dictionary) -> void:
	var bank := Studio.Bank
	var m: PackedVector2Array = Studio.mesh_of(recipe)
	var bad := []
	for t in range(bank.openings * 3, bank.triangles.size(), 3):
		var a := bank.triangles[t]
		var b := bank.triangles[t + 1]
		var c := bank.triangles[t + 2]
		var before := (bank.canon[b] - bank.canon[a]).cross(bank.canon[c] - bank.canon[a])
		var now := (m[b] - m[a]).cross(m[c] - m[a])
		if absf(before) > 6.0 and before * now < 0.0 and absf(now) > 6.0:
			bad.append("%d-%d-%d:%d" % [a, b, c, roundi(absf(now))])
	print("rosto %d cast %s cicatriz %s marcas %s cura %s viradas %d %s" % [n, recipe.parts, recipe.scar_track, recipe.marks, recipe.healing, bad.size(), " ".join(bad.slice(0, 14))])
